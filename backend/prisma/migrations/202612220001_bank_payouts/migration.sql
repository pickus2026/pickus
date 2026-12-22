ALTER TABLE "CaptainWithdrawal" ALTER COLUMN "gpayNumber" DROP NOT NULL;
ALTER TABLE "CaptainWithdrawal" ADD COLUMN "bankAccount" JSONB NOT NULL DEFAULT '{}';
