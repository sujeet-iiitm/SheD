// Loaded before every test file: points the app at "<database>_test" and Redis DB 1,
// so tests never touch development data.
import "dotenv/config";

const db = new URL(process.env.DATABASE_URL!);
if (!db.pathname.endsWith("_test")) db.pathname += "_test";
process.env.DATABASE_URL = db.toString();

const redis = new URL(process.env.REDIS_URL!);
redis.pathname = "/1";
process.env.REDIS_URL = redis.toString();
process.env.NODE_ENV = "test";
process.env.SMS_PROVIDER = "console";
process.env.FIREBASE_SERVICE_ACCOUNT_PATH = "";
process.env.FIREBASE_SERVICE_ACCOUNT_JSON = "";
