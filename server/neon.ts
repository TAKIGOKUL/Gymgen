import { defineConfig } from "@neon/config/v1";

// Seeded by `neon config init --from-branch` from production.
// The AI Gateway is not readable from a branch (always available, credential-gated), so add
// `aiGateway: true` if the policy should declare it.
export default defineConfig({
  preview: {
    realtime: true,
  },
  auth: true,
  functions: {
    api: {
      name: "gymgen api",
      source: "src/function.ts",
      env: {
        BETTER_AUTH_SECRET: { value: process.env.BETTER_AUTH_SECRET, required: true },
        BETTER_AUTH_URL: { value: process.env.BETTER_AUTH_URL, required: true },
        GOOGLE_CLIENT_ID: { value: process.env.GOOGLE_CLIENT_ID, required: false, onUndefined: "skip" },
        GOOGLE_CLIENT_SECRET: { value: process.env.GOOGLE_CLIENT_SECRET, required: false, onUndefined: "skip" },
      },
    },
  },
  buckets: {
    uploads: { access: "private" },
  },
});
