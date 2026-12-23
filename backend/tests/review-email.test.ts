import { test } from "node:test";
import assert from "node:assert/strict";
import nodemailer from "nodemailer";
import { sendReviewEmail } from "../src/review-email.js";
import { reviewEmailTemplate } from '../src/review-email-template.js';

test('HTML email escapes rider names and rejection reasons', () => {
  const mail = reviewEmailTemplate('<Rider>', 'rejected', '<script>bad</script>\nNew image needed');
  assert.ok(!mail.html.includes('<script>'));
  assert.match(mail.html, /&lt;Rider&gt;/);
  assert.match(mail.html, /&lt;script&gt;bad&lt;\/script&gt;<br>New image needed/);
  assert.match(mail.text, /New image needed/);
});

test("review emails contain the decision and reason, and report SMTP failures", async () => {
  const keys = ["SMTP_HOST", "SMTP_PORT", "SMTP_USER", "SMTP_PASSWORD", "SMTP_FROM"];
  const previous = keys.map(key => process.env[key]);
  const create = nodemailer.createTransport;
  const messages: any[] = [];
  let fail = false;
  try {
    for (const key of keys) delete process.env[key];
    assert.equal(await sendReviewEmail("rider@example.com", "Rider", "approved"), "not_configured");
    Object.assign(process.env, { SMTP_HOST: "smtp.example.com", SMTP_PORT: "587", SMTP_USER: "user", SMTP_PASSWORD: "password", SMTP_FROM: "riders@example.com" });
    nodemailer.createTransport = (() => ({
      sendMail: async (mail: any) => { if (fail) throw new Error("SMTP failed"); messages.push(mail); },
      close: () => {},
    })) as any;
    assert.equal(await sendReviewEmail("rider@example.com", "Rider", "approved"), "sent");
    assert.match(messages[0].subject, /verified/);
    assert.equal(await sendReviewEmail("rider@example.com", "Rider", "rejected", "Licence image is unreadable"), "sent");
    assert.match(messages[1].text, /Licence image is unreadable/);
    fail = true;
    assert.equal(await sendReviewEmail("rider@example.com", "Rider", "approved"), "failed");
  } finally {
    nodemailer.createTransport = create;
    keys.forEach((key, index) => { if (previous[index] === undefined) delete process.env[key]; else process.env[key] = previous[index]; });
  }
});
