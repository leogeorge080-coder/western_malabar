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

type ExistingOrderRow = {
  id?: string | null;
  order_number?: string | null;
  qr_code_value?: string | null;
  subtotal_cents?: number | null;
  delivery_fee_cents?: number | null;
  promo_discount_cents?: number | null;
  promo_delivery_fee_waived_cents?: number | null;
  promo_bonus_points?: number | null;
  reward_discount_cents?: number | null;
  points_redeemed?: number | null;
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
  const res = await fetch(
    `${supabaseUrl}/rest/v1/rpc/place_order_v2_idempotent`,
    {
    method: "POST",
    headers: {
      Authorization: authHeader,
      apikey: supabaseAnonKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
  },
  );

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`place_order_v2_idempotent failed: ${text}`);
  }

  return await res.json();
}

function toOrderResult(existing: ExistingOrderRow) {
  return {
    order_id: String(existing.id ?? ""),
    order_number: String(existing.order_number ?? ""),
    qr_code_value: String(existing.qr_code_value ?? ""),
    subtotal_cents: Number(existing.subtotal_cents ?? 0),
    delivery_fee_cents: Number(existing.delivery_fee_cents ?? 0),
    promo_discount_cents: Number(existing.promo_discount_cents ?? 0),
    promo_delivery_fee_waived_cents: Number(
      existing.promo_delivery_fee_waived_cents ?? 0,
    ),
    promo_bonus_points: Number(existing.promo_bonus_points ?? 0),
    reward_discount_cents: Number(existing.reward_discount_cents ?? 0),
    points_redeemed: Number(existing.points_redeemed ?? 0),
    total_cents: Number(existing.total_cents ?? 0),
  };
}

async function findExistingOrderByPaymentIntent(
  supabaseUrl: string,
  supabaseAnonKey: string,
  authHeader: string,
  userId: string,
  paymentIntentId: string,
): Promise<ExistingOrderRow | null> {
  const query =
    `${supabaseUrl}/rest/v1/orders` +
    `?select=id,order_number,qr_code_value,subtotal_cents,delivery_fee_cents,promo_discount_cents,promo_delivery_fee_waived_cents,promo_bonus_points,reward_discount_cents,points_redeemed,total_cents` +
    `&user_id=eq.${encodeURIComponent(userId)}` +
    `&stripe_payment_intent_id=eq.${encodeURIComponent(paymentIntentId)}` +
    `&order=created_at.desc` +
    `&limit=1`;

  const res = await fetch(query, {
    headers: {
      Authorization: authHeader,
      apikey: supabaseAnonKey,
    },
  });

  if (!res.ok) return null;

  const rows = await res.json();
  if (!Array.isArray(rows) || rows.length == 0) return null;

  return rows[0] as ExistingOrderRow;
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
    const requestIdempotencyKey = String(body?.idempotency_key ?? "").trim();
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

    const existingOrder = await findExistingOrderByPaymentIntent(
      supabaseUrl,
      supabaseAnonKey,
      authHeader,
      String(user.id),
      paymentIntentId,
    );
    if (existingOrder?.id) {
      return new Response(
        JSON.stringify(toOrderResult(existingOrder)),
        {
          headers: {
            ...corsHeaders,
            "Content-Type": "application/json",
          },
        },
      );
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

    const paymentIntentCheckoutRequestKey = String(
      paymentIntent.metadata.checkout_request_key ?? "",
    ).trim();
    const effectiveIdempotencyKey =
      requestIdempotencyKey ||
      paymentIntentCheckoutRequestKey ||
      `legacy_${paymentIntentId}`;
    if (
      requestIdempotencyKey &&
      paymentIntentCheckoutRequestKey &&
      paymentIntentCheckoutRequestKey !== requestIdempotencyKey
    ) {
      throw new Error(
        "Payment intent idempotency key does not match checkout request",
      );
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
        p_idempotency_key: effectiveIdempotencyKey,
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
