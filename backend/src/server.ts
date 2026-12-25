import "dotenv/config";
import { app } from "./app.js";
import { assertAuthConfig } from "./middleware/auth.js";

// Fail fast at startup: JWT_SECRET (>= 32 chars) is required in every
// environment, including local development. There is no fallback secret.
assertAuthConfig();

const PORT = process.env.PORT || 5000;

app.listen(PORT, () => {
  console.log(`Fixilex API Server running live on http://localhost:${PORT}`);
  console.log(`Health Check: http://localhost:${PORT}/api/health`);
  console.log(`Catalog Brands: http://localhost:${PORT}/api/catalog/brands`);
});
