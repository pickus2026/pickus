import nodemailer from "nodemailer";

export async function sendReviewEmail(to: string, name: string, status: "approved" | "rejected", reason?: string): Promise<"sent" | "not_configured" | "failed"> {
  const { SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASSWORD, SMTP_FROM } = process.env;
  if (!SMTP_HOST || !SMTP_PORT || !SMTP_USER || !SMTP_PASSWORD || !SMTP_FROM) return "not_configured";
  const port = Number(SMTP_PORT);
  if (!Number.isInteger(port) || port < 1 || port > 65535) return "not_configured";
  const transport = nodemailer.createTransport({
    host: SMTP_HOST, port, secure: port === 465,
    requireTLS: port !== 465,
    auth: { user: SMTP_USER, pass: SMTP_PASSWORD },
    connectionTimeout: 10000, greetingTimeout: 10000, socketTimeout: 15000,
  });
  try {
    await transport.sendMail({
      from: SMTP_FROM, to,
      subject: status === "approved" ? "Pickus Rider registration verified" : "Pickus Rider registration rejected",
      text: status === "approved"
        ? `Hello ${name},\n\nYour Pickus Rider registration has been verified. Open the rider app to continue.\n\nPickus Rider Team`
        : `Hello ${name},\n\nYour Pickus Rider registration has been rejected.\n\nReason: ${reason}\n\nPlease contact support if you need help.\n\nPickus Rider Team`,
    });
    return "sent";
  } catch {
    // Do not log SMTP credentials, recipient details, or provider responses.
    return "failed";
  } finally { transport.close(); }
}
