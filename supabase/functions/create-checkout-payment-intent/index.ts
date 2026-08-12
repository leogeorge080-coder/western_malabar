import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import Stripe from "https://esm.sh/stripe@14.25.0?target=deno";
import {
  createCustomerEphemeralKey,
  findOrCreateStripeCustomer,
} from "../_shared/stripe_customer.ts";

type CartItemInput = {
  product_id?: string;
  qty?: number;
};

type DeliverySlotRow = {
  slot_label?: string | null;
  is_available?: boolean | null;
};

type ProductRow = {
  id: string;
  is_active: boolean;
  is_available: boolean;
  is_frozen: boolean | null;
  price_cents: number | null;
  is_weekly_deal: boolean | null;
  deal_price_cents: number | null;
  deal_starts_at: string | null;
  deal_ends_at: string | null;
  stock_qty: number | null;
  available_qty: number | null;
  name?: string | null;
};

type CheckoutSummary = {
  can_place_order?: boolean;
  blockers?: Array<{ message?: string | null }>;
  subtotal_cents?: number | null;
  eligible_subtotal_cents?: number | null;
  delivery_fee_cents?: number | null;
  promo_discount_cents?: number | null;
  promo_delivery_fee_waived_cents?: number | null;
  promo_bonus_points?: number | null;
  promo_code_id?: string | null;
  promo_campaign_id?: string | null;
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

function isActiveDeal(product: ProductRow): boolean {
  if (
    product.is_weekly_deal !== true ||
    product.deal_price_cents == null ||
    product.deal_starts_at == null ||
    product.deal_ends_at == null
  ) {
    return false;
  }

  const now = Date.now();
  const start = new Date(product.deal_starts_at).getTime();
  const end = new Date(product.deal_ends_at).getTime();

  if (Number.isNaN(start) || Number.isNaN(end)) return false;
  return now >= start && now <= end;
}

function finalPriceCents(product: ProductRow): number {
  if (isActiveDeal(product)) {
    return Number(product.deal_price_cents ?? 0);
  }
  return Number(product.price_cents ?? 0);
}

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

async function fetchProductsByIds(
  supabaseUrl: string,
  supabaseAnonKey: string,
  authHeader: string,
  productIds: string[],
): Promise<Map<string, ProductRow>> {
  const uniqueIds = [...new Set(productIds)];
  if (uniqueIds.length === 0) {
    throw new Error("Cart is empty");
  }

  const inList = uniqueIds.map((id) => `"${id}"`).join(",");
  const url =
    `${supabaseUrl}/rest/v1/products` +
    `?select=id,name,is_active,is_available,is_frozen,price_cents,is_weekly_deal,deal_price_cents,deal_starts_at,deal_ends_at,stock_qty,available_qty` +
    `&id=in.(${encodeURIComponent(inList)})`;

  const res = await fetch(url, {
    headers: {
      Authorization: authHeader,
      apikey: supabaseAnonKey,
    },
  });

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`Failed to fetch products: ${text}`);
  }

  const rows = (await res.json()) as ProductRow[];
  const byId = new Map<string, ProductRow>();

  for (const row of rows) {
    byId.set(row.id, row);
  }

  return byId;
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
    const rawIdempotencyKey = String(body?.idempotency_key ?? "").trim();
    const idempotencyKey = rawIdempotencyKey.length > 180
      ? rawIdempotencyKey.slice(0, 180)
      : rawIdempotencyKey;
    const cartItems = body?.cart_items as CartItemInput[] | undefined;
    const deliveryType = body?.delivery_type;
    const deliverySlot = String(body?.delivery_slot ?? "").trim();
    const useRewards = body?.use_rewards === true;
    const allowSavedPaymentMethods = body?.allow_saved_payment_methods === true;
    const saveCardForFuture = body?.save_card_for_future !== false;
    const substitutionPreference = String(
      body?.substitution_preference ?? "no_substitutions",
    ).trim();
    const substitutionNotes = String(body?.substitution_notes ?? "").trim();
    const promoCode = String(body?.promo_code ?? "").trim();
    const postcode = String(body?.address?.postcode ?? "").trim();

    if (!Array.isArray(cartItems) || cartItems.length === 0) {
      throw new Error("Cart is empty");
    }

    if (
      deliveryType !== "home_delivery" &&
      deliveryType !== "local_pickup"
    ) {
      throw new Error("Invalid delivery type");
    }

    if (!deliverySlot) {
      throw new Error("Delivery slot is required");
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

    const productIds = cartItems.map((item) => String(item?.product_id ?? ""));
    const productsById = await fetchProductsByIds(
      supabaseUrl,
      supabaseAnonKey,
      authHeader,
      productIds,
    );

    for (const item of cartItems) {
      const productId = String(item?.product_id ?? "").trim();
      const qty = Number(item?.qty ?? 0);

      if (!productId) {
        throw new Error("Missing product_id");
      }

      if (!Number.isInteger(qty) || qty <= 0) {
        throw new Error("Invalid cart quantity");
      }

      const product = productsById.get(productId);
      if (!product) {
        throw new Error(`Invalid product in cart: ${productId}`);
      }

      if (product.is_active !== true) {
        throw new Error(`Inactive product in cart: ${product.name ?? productId}`);
      }

      if (product.is_available !== true) {
        throw new Error(`Unavailable product in cart: ${product.name ?? productId}`);
      }

      const unit = finalPriceCents(product);
      if (!Number.isInteger(unit) || unit <= 0) {
        throw new Error(`Invalid product price for: ${product.name ?? productId}`);
      }

      if (
        product.stock_qty != null &&
        product.stock_qty >= 0 &&
        qty > product.stock_qty
      ) {
        throw new Error(`Insufficient stock for: ${product.name ?? productId}`);
      }

      if (
        product.available_qty != null &&
        product.available_qty >= 0 &&
        qty > product.available_qty
      ) {
        throw new Error(
          `Insufficient available quantity for: ${product.name ?? productId}`,
        );
      }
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

    const subtotalCents = Number(summary.subtotal_cents ?? 0);
    const eligibleSubtotalCents = Number(summary.eligible_subtotal_cents ?? 0);
    const deliveryFee = Number(summary.delivery_fee_cents ?? 0);
    const promoDiscount = Number(summary.promo_discount_cents ?? 0);
    const promoDeliveryFeeWaived = Number(
      summary.promo_delivery_fee_waived_cents ?? 0,
    );
    const promoBonusPoints = Number(summary.promo_bonus_points ?? 0);
    const rewardDiscount = Number(summary.reward_discount_cents ?? 0);
    const pointsToRedeem = Number(summary.points_redeemed ?? 0);
    const total = Number(summary.total_cents ?? 0);

    if (!Number.isInteger(total) || total < 0) {
      throw new Error("Invalid total calculation");
    }

    let customerId: string | null = null;
    let customerEphemeralKeySecret: string | null = null;

    if (allowSavedPaymentMethods && user.is_anonymous !== true) {
      const customer = await findOrCreateStripeCustomer(stripe, user);
      customerId = customer.id;
      customerEphemeralKeySecret = await createCustomerEphemeralKey(
        stripe,
        customer.id,
      );
    }

    const paymentIntent = await stripe.paymentIntents.create(
      {
        amount: total,
        currency: "gbp",
        customer: customerId ?? undefined,
        automatic_payment_methods: { enabled: true },
        setup_future_usage: customerId && saveCardForFuture
          ? "off_session"
          : undefined,
        metadata: {
          user_id: String(user.id),
          delivery_type: String(deliveryType),
          delivery_slot: deliverySlot,
          promo_code: promoCode,
          promo_code_id: String(summary.promo_code_id ?? ""),
          promo_campaign_id: String(summary.promo_campaign_id ?? ""),
          promo_discount_cents: String(promoDiscount),
          promo_delivery_fee_waived_cents: String(promoDeliveryFeeWaived),
          promo_bonus_points: String(promoBonusPoints),
          reward_discount_cents: String(rewardDiscount),
          points_to_redeem: String(pointsToRedeem),
          substitution_preference: substitutionPreference || "no_substitutions",
          substitution_notes: substitutionNotes,
          checkout_request_key: idempotencyKey,
        },
      },
      idempotencyKey
        ? { idempotencyKey: `checkout_pi_${String(user.id)}_${idempotencyKey}` }
        : undefined,
    );

    return new Response(
      JSON.stringify({
        clientSecret: paymentIntent.client_secret,
        paymentIntentId: paymentIntent.id,
        customerId,
        customerEphemeralKeySecret,
        subtotal_cents: subtotalCents,
        eligible_subtotal_cents: eligibleSubtotalCents,
        delivery_fee_cents: deliveryFee,
        promo_discount_cents: promoDiscount,
        promo_delivery_fee_waived_cents: promoDeliveryFeeWaived,
        promo_bonus_points: promoBonusPoints,
        reward_discount_cents: rewardDiscount,
        points_to_redeem: pointsToRedeem,
        total_cents: total,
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
