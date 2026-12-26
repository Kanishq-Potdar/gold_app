import { createIngestionHandler } from "./handler.ts";

Deno.serve(createIngestionHandler((name) => Deno.env.get(name)));
