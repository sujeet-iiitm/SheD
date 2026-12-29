import "dotenv/config";
import { PrismaPg } from "@prisma/adapter-pg";
import { PrismaClient, Role } from "../src/generated/prisma/client.js";

const need = (key: string) => {
  const value = process.env[key];
  if (!value) throw new Error(`${key} is missing in .env`);
  return value;
};

const prisma = new PrismaClient({
  adapter: new PrismaPg({ connectionString: need("DATABASE_URL") }),
});

async function main() {
  const email = need("ADMIN_EMAIL").trim().toLowerCase();

  await prisma.user.upsert({
    where: { email },
    update: { role: Role.ADMIN, isActive: true },
    create: { email, name: "SheD Admin", role: Role.ADMIN },
  });

  await prisma.platformSetting.upsert({
    where: { id: 1 },
    update: {}, // never overwrite settings the admin has changed
    create: {
      id: 1,
      centerLat: Number(need("CENTER_LAT")),
      centerLng: Number(need("CENTER_LNG")),
      radiusKm: Number(need("RADIUS_KM")),
      roadFactor: 1.3,
      codMaxPaise: 200000,
      feeTiers: [
        { upToKm: 2, feePaise: 1500 },
        { upToKm: 4, feePaise: 2500 },
        { upToKm: 6, feePaise: 3500 },
      ],
    },
  });

  console.log(`Seeded admin ${email} and platform settings`);
}

main().finally(() => prisma.$disconnect());
