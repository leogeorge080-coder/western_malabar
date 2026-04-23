import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import Stripe from "https://esm.sh/stripe@14.25.0?target=deno";

type CartItemInput = {
  product_id?: string;
  qty?: number;
};

type DeliverySlotRow = {
  slot_label?: string | null;
  is_available?: boolean | null;
};

type CheckoutSummary = {
  can_place_order?: boolean;
  blockers?: Array<{ message?: string | null }>;
  total_cents?: number | null;
};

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

  return user;
}

async function fetchCheckoutSummary(
  supabaseUrl: string,
  supabaseAnonKey: string,
  authHeader: string,
  deliveryType: string,
  useRewards: boolean,
  cartItems: CartItemInput[],
  postcode: string | null,
  promoCode: string | null,
): Promise<CheckoutSummary> {
  const res = await fetch(
    `${supabaseUrl}/rest/v1/rpc/get_checkout_summary_v2_atomic`,
    {
      method: "POST",
      headers: {
        Authorization: authHeader,
        apikey: supabaseAnonKey,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        p_delivery_type: deliveryType,
        p_use_rewards: useRewards,
        p_cart_items: cartItems,
        p_postcode: postcode,
        p_promo_code: promoCode,
      }),
    },
  );

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`Failed to fetch checkout summary: ${text}`);
  }

  return await res.json() as CheckoutSummary;
}

async function fetchAvailableDeliverySlots(
  supabaseUrl: string,
  supabaseAnonKey: string,
  authHeader: string,
  deliveryType: string,
): Promise<DeliverySlotRow[] | null> {
  const res = await fetch(
    `${supabaseUrl}/rest/v1/rpc/get_delivery_slot_options`,
    {
      method: "POST",
      headers: {
        Authorization: authHeader,
        apikey: supabaseAnonKey,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        p_delivery_type: deliveryType,
      }),
    },
  );

  if (!res.ok) {
    return null;
  }

  const rows = (await res.json()) as DeliverySlotRow[];
  return Array.isArray(rows) ? rows : null;
}

async function placeOrder(
  supabaseUrl: string,
  supabaseAnonKey: string,
  authHeader: string,
  payload: Record<string, unknown>,
) {
  const res = await fetch(`${supabaseUrl}/rest/v1/rpc/place_order_v2_atomic`, {
    method: "POST",
    headers: {
      Authorization: authHeader,
      apikey: supabaseAnonKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
  });

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`place_order_v2_atomic failed: ${text}`);
  }

  return await res.json();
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
    const paymentIntentId = String(body?.payment_intent_id ?? "").trim();
    const address = body?.address;
    const addressId = body?.address_id ?? null;
    const deliveryType = String(body?.delivery_type ?? "").trim();
    const deliverySlot = String(body?.delivery_slot ?? "").trim();
    const substitutionPreference = String(
      body?.substitution_preference ?? "no_substitutions",
    ).trim();
    const substitutionNotes = String(body?.substitution_notes ?? "").trim();
    const paymentMethod = String(body?.payment_method ?? "").trim();
    const useRewards = body?.use_rewards === true;
    const cartItems = body?.cart_items as CartItemInput[] | undefined;
    const promoCode = String(body?.promo_code ?? "").trim();
    const postcode = String(address?.postcode ?? "").trim();

    if (!paymentIntentId) {
      throw new Error("Payment intent id is required");
    }

    if (!Array.isArray(cartItems) || cartItems.length === 0) {
      throw new Error("Cart is empty");
    }

    const slotOptions = await fetchAvailableDeliverySlots(
      supabaseUrl,
      supabaseAnonKey,
      authHeader,
      deliveryType,
    );

    if (slotOptions != null && slotOptions.length > 0) {
      const selected = slotOptions.find((slot) =>
        String(slot.slot_label ?? "") === deliverySlot
      );

      if (!selected || selected.is_available !== true) {
        throw new Error("Selected delivery slot is no longer available");
      }
    }

    const paymentIntent = await stripe.paymentIntents.retrieve(paymentIntentId);

    if (!paymentIntent || paymentIntent.id !== paymentIntentId) {
      throw new Error("Payment intent not found");
    }

    if (paymentIntent.status !== "succeeded") {
      throw new Error("Payment has not completed successfully");
    }

    const paymentIntentUserId = String(paymentIntent.metadata.user_id ?? "").trim();
    if (paymentIntentUserId && paymentIntentUserId !== String(user.id)) {
      throw new Error("Payment intent does not belong to this user");
    }

    const paymentIntentDeliveryType = String(
      paymentIntent.metadata.delivery_type ?? "",
    ).trim();
    if (paymentIntentDeliveryType && paymentIntentDeliveryType !== deliveryType) {
      throw new Error("Payment intent delivery type does not match checkout");
    }

    const paymentIntentDeliverySlot = String(
      paymentIntent.metadata.delivery_slot ?? "",
    ).trim();
    if (paymentIntentDeliverySlot && paymentIntentDeliverySlot !== deliverySlot) {
      throw new Error("Payment intent delivery slot does not match checkout");
    }

    const paymentIntentPromoCode = String(
      paymentIntent.metadata.promo_code ?? "",
    ).trim().toUpperCase();
    const requestedPromoCode = promoCode.toUpperCase();
    if (paymentIntentPromoCode != requestedPromoCode) {
      throw new Error("Payment intent promo code does not match checkout");
    }

    const summary = await fetchCheckoutSummary(
      supabaseUrl,
      supabaseAnonKey,
      authHeader,
      deliveryType,
      useRewards,
      cartItems,
      postcode || null,
      promoCode || null,
    );

    if (summary.can_place_order !== true) {
      const blockerMessage = summary.blockers?.find((blocker) =>
        typeof blocker?.message === "string" && blocker.message.trim().length > 0
      )?.message;
      throw new Error(blockerMessage?.trim() || "Checkout validation failed");
    }

    const expectedTotal = Number(summary.total_cents ?? 0);
    if (!Number.isInteger(expectedTotal) || expectedTotal < 0) {
      throw new Error("Invalid checkout total");
    }

    if (paymentIntent.amount !== expectedTotal) {
      throw new Error("Payment total does not match the latest checkout total");
    }

    const result = await placeOrder(
      supabaseUrl,
      supabaseAnonKey,
      authHeader,
      {
        p_address: {
          ...address,
          substitution_preference: substitutionPreference,
          substitution_notes: substitutionNotes,
        },
        p_address_id: addressId,
        p_delivery_type: deliveryType,
        p_delivery_slot: deliverySlot,
        p_payment_method: paymentMethod || "card",
        p_payment_status: "paid",
        p_stripe_payment_intent_id: paymentIntentId,
        p_use_rewards: useRewards,
        p_cart_items: cartItems,
        p_promo_code: promoCode || null,
      },
    );

    return new Response(
      JSON.stringify(result),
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
