import Fastify from "fastify"; // Vercel finds the entry point by its fastify import
import { ZodError } from "zod";

/** What is wrong with the settings: names and rules only, never values. */
function problems(err: unknown): string[] {
  if (err instanceof ZodError) return err.issues.map((i) => [i.path.join("."), i.message].filter(Boolean).join(": "));
  const code = (err as { code?: unknown }).code;
  if (typeof code === "string" && code.startsWith("app/")) {
    return ["The Firebase service account key is not valid. Check FIREBASE_SERVICE_ACCOUNT_JSON (or ..._PATH)"];
  }
  return ["Unexpected startup error. See the runtime logs"];
}

try {
  await import("./start.js");
} catch (err) {
  if (!process.env.VERCEL) throw err;
  // Vercel would show only FUNCTION_INVOCATION_FAILED, so say which setting to fix instead.
  console.error(err);
  const app = Fastify();
  app.setNotFoundHandler((_req, reply) =>
    reply.code(503).send({
      success: false,
      error: { code: "NOT_CONFIGURED", message: "The server is not set up correctly.", problems: problems(err) },
    }),
  );
  await app.ready();
  void app.listen({ port: 4000, host: "0.0.0.0" }); // not awaited, see start.ts
}
