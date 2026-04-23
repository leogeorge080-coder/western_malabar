import Stripe from "https://esm.sh/stripe@14.25.0?target=deno";

export type AuthenticatedUser = {
  id: string;
  email?: string | null;
  phone?: string | null;
  user_metadata?: Record<string, unknown> | null;
};

function escapeStripeQuery(value: string): string {
  return value.replace(/\\/g, "\\\\").replace(/'/g, "\\'");
}

function resolveCustomerName(user: AuthenticatedUser): string {
  const metadata = user.user_metadata ?? {};
  const fullName = String(metadata.full_name ?? metadata.name ?? "").trim();

  if (fullName) return fullName;
  if (user.email && user.email.trim()) {
    return user.email.trim().split("@")[0];
  }

  return "Malabar Hub Customer";
}

export async function findOrCreateStripeCustomer(
  stripe: Stripe,
  user: AuthenticatedUser,
): Promise<Stripe.Customer> {
  const queryUserId = escapeStripeQuery(String(user.id));
  const search = await stripe.customers.search({
    query: `metadata['supabase_user_id']:'${queryUserId}'`,
    limit: 1,
  });

  const existing = search.data.find((customer) => !customer.deleted);
  if (existing && !("deleted" in existing && existing.deleted)) {
    return existing as Stripe.Customer;
  }

  return await stripe.customers.create({
    email: user.email?.trim() || undefined,
    phone: user.phone?.trim() || undefined,
    name: resolveCustomerName(user),
    metadata: {
      supabase_user_id: String(user.id),
    },
  });
}

export async function createCustomerEphemeralKey(
  stripe: Stripe,
  customerId: string,
): Promise<string> {
  const ephemeralKey = await stripe.ephemeralKeys.create(
    { customer: customerId },
    { apiVersion: "2023-10-16" },
  );

  if (!ephemeralKey.secret) {
    throw new Error("Failed to create Stripe ephemeral key");
  }

  return ephemeralKey.secret;
}
