import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import Stripe from "https://esm.sh/stripe@14.25.0?target=deno";

type PendingOrderRow = {
  id: string;
  order_number: string | null;
  payment_status: string | null;
  stripe_payment_intent_id: string | null;
};

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-reconcile-token",
};

const stripeSecretKey = Deno.env.get("STRIPE_SECRET_KEY");
const supabaseUrl = Deno.env.get("SUPABASE_URL");
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const reconcileToken = Deno.env.get("RECONCILE_JOB_TOKEN");

if (!stripeSecretKey) throw new Error("Missing STRIPE_SECRET_KEY");
if (!supabaseUrl) throw new Error("Missing SUPABASE_URL");
if (!serviceRoleKey) throw new Error("Missing SUPABASE_SERVICE_ROLE_KEY");

const stripe = new Stripe(stripeSecretKey, {
  apiVersion: "2023-10-16",
});

async function fetchPendingCardOrders(limit: number): Promise<PendingOrderRow[]> {
  const url =
    `${supabaseUrl}/rest/v1/orders` +
    `?select=id,order_number,payment_status,stripe_payment_intent_id` +
    `&payment_method=eq.card` +
    `&stripe_payment_intent_id=not.is.null` +
    `&payment_status=neq.paid` +
    `&order=created_at.desc` +
    `&limit=${limit}`;

  const res = await fetch(url, {
    headers: {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
    },
  });

  if (!res.ok) {
    throw new Error(`Failed to fetch pending card orders: ${await res.text()}`);
  }

  const rows = await res.json();
  if (!Array.isArray(rows)) return [];
  return rows as PendingOrderRow[];
}

async function updateOrderPaymentStatus(orderId: string, paymentStatus: string) {
  const url = `${supabaseUrl}/rest/v1/orders?id=eq.${encodeURIComponent(orderId)}`;
  const res = await fetch(url, {
    method: "PATCH",
    headers: {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
      "Content-Type": "application/json",
      Prefer: "return=minimal",
    },
    body: JSON.stringify({
      payment_status: paymentStatus,
    }),
  });

  if (!res.ok) {
    throw new Error(`Failed to update order ${orderId}: ${await res.text()}`);
  }
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    if (req.method !== "POST") {
      return new Response(
        JSON.stringify({ error: "Method not allowed" }),
        { status: 405, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    if (reconcileToken) {
      const incomingToken = req.headers.get("x-reconcile-token");
      if (incomingToken != reconcileToken) {
        return new Response(
          JSON.stringify({ error: "Unauthorized reconcile token" }),
          { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }
    }

    const body = await req.json().catch(() => ({}));
    const maxRows = Math.min(
      Math.max(Number(body?.max_rows ?? 100), 1),
      500,
    );
    const dryRun = body?.dry_run === true;

    const pendingOrders = await fetchPendingCardOrders(maxRows);

    let paidMarked = 0;
    let failedMarked = 0;
    let untouched = 0;
    const details: Array<Record<string, string>> = [];

    for (const order of pendingOrders) {
      const paymentIntentId = String(order.stripe_payment_intent_id ?? "").trim();
      if (!paymentIntentId) {
        untouched++;
        continue;
      }

      const paymentIntent = await stripe.paymentIntents.retrieve(paymentIntentId);
      const stripeStatus = String(paymentIntent.status ?? "").trim();

      if (stripeStatus === "succeeded") {
        if (!dryRun) {
          await updateOrderPaymentStatus(order.id, "paid");
        }
        paidMarked++;
        details.push({
          order_id: order.id,
          order_number: String(order.order_number ?? ""),
          from: String(order.payment_status ?? ""),
          to: "paid",
          stripe_status: stripeStatus,
        });
        continue;
      }

      if (stripeStatus === "canceled" || stripeStatus === "requires_payment_method") {
        if (!dryRun) {
          await updateOrderPaymentStatus(order.id, "payment_failed");
        }
        failedMarked++;
        details.push({
          order_id: order.id,
          order_number: String(order.order_number ?? ""),
          from: String(order.payment_status ?? ""),
          to: "payment_failed",
          stripe_status: stripeStatus,
        });
        continue;
      }

      untouched++;
    }

    return new Response(
      JSON.stringify({
        scanned: pendingOrders.length,
        paid_marked: paidMarked,
        failed_marked: failedMarked,
        untouched,
        dry_run: dryRun,
        details,
      }),
      {
        headers: {
          ...corsHeaders,
          "Content-Type": "application/json",
        },
      },
    );
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    return new Response(
      JSON.stringify({ error: message }),
      {
        status: 400,
        headers: {
          ...corsHeaders,
          "Content-Type": "application/json",
        },
      },
    );
  }
});
