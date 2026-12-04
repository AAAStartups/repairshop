declare module "cloudflare:node" {
  export function httpServerHandler(options: { port: number }): {
    fetch: (
      request: Request,
      env: Record<string, string | undefined>,
      ctx: { waitUntil: (promise: Promise<unknown>) => void }
    ) => Promise<Response>;
  };
}
