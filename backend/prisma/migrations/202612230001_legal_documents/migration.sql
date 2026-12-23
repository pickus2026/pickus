CREATE TABLE "LegalDocument" (
  "id" TEXT NOT NULL,
  "content" TEXT NOT NULL,
  "visible" BOOLEAN NOT NULL DEFAULT true,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "LegalDocument_pkey" PRIMARY KEY ("id")
);
