import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import Stripe from "https://esm.sh/stripe@14.25.0?target=deno";
import { findOrCreateStripeCustomer } from "../_shared/stripe_customer.ts";

const stripeSecretKey = Deno.env.get("STRIPE_SECRET_KEY");
if (!stripeSecretKey) {
  throw new Error("Missing STRIPE_SECRET_KEY");
}

const stripe = new Stripe(stripeSecretKey, {
  apiVersion: "2023-10-16",
});

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
};

async function fetchAuthenticatedUser(
  supabaseUrl: string,
  supabaseAnonKey: string,
  authHeader: string,
) {
  const userRes = await fetch(`${supabaseUrl}/auth/v1/user`, {
    headers: {
      Authorization: authHeader,
      apikey: supabaseAnonKey,
    },
  });

  if (!userRes.ok) {
    const userText = await userRes.text();
    throw new Error(`Failed to fetch authenticated user: ${userText}`);
  }

  const user = await userRes.json();
  if (!user?.id) {
    throw new Error("Unauthorized user");
  }

  if (user.is_anonymous === true) {
    throw new Error("Please sign in to manage saved cards");
  }

  return user;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");

    if (!supabaseUrl || !supabaseAnonKey) {
      throw new Error("Missing required environment variables");
    }

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      throw new Error("Missing Authorization header");
    }

    const user = await fetchAuthenticatedUser(
      supabaseUrl,
      supabaseAnonKey,
      authHeader,
    );

    const body = await req.json();
    const paymentMethodId = String(body?.payment_method_id ?? "").trim();

    if (!paymentMethodId) {
      throw new Error("payment_method_id is required");
    }

    const customer = await findOrCreateStripeCustomer(stripe, user);
    const paymentMethod = await stripe.paymentMethods.retrieve(paymentMethodId);

    if (!paymentMethod || paymentMethod.customer !== customer.id) {
      throw new Error("Saved card not found for this account");
    }

    await stripe.paymentMethods.detach(paymentMethodId);

    return new Response(
      JSON.stringify({
        ok: true,
        paymentMethodId,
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
