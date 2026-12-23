const escapeHtml = (value: string) => value.replace(/[&<>"']/g, char => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[char]!));

export function reviewEmailTemplate(name: string, status: 'approved' | 'rejected', reason?: string) {
  const approved = status === 'approved';
  const title = approved ? 'You are verified!' : 'Your registration needs attention';
  const summary = approved ? 'Your Pickus Rider registration has been verified.' : 'Your Pickus Rider registration has been rejected. Please review the reason below.';
  const next = approved ? 'Open the Pickus Rider app to check your account and continue.' : 'Open the Pickus Rider app to review your documents. Contact Help & support if you need assistance.';
  const detail = reason?.trim() || 'Please contact Help & support for details.';
  const accent = approved ? '#024386' : '#B42336';
  const pale = approved ? '#D8FBF5' : '#FDECEF';
  return {
    subject: approved ? 'Pickus Rider registration verified' : 'Pickus Rider registration rejected',
    text: `Hello ${name},\n\n${summary}\n\n${approved ? '' : `Reason: ${detail}\n\n`}${next}\n\nPickus Rider Team`,
    html: `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>${title}</title></head>
<body style="margin:0;padding:0;background:#F2FBFC;font-family:Arial,Helvetica,sans-serif;color:#07090D;">
<div style="display:none;max-height:0;overflow:hidden;">${summary}</div>
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#F2FBFC;"><tr><td align="center" style="padding:32px 12px;">
<table role="presentation" width="600" cellspacing="0" cellpadding="0" style="width:100%;max-width:600px;background:#ffffff;border:1px solid #dce9ed;border-radius:20px;">
<tr><td style="padding:28px 32px;border-top:6px solid #02A8C3;border-bottom:3px solid #3EF0D6;background:#F2FBFC;"><span style="font-size:34px;font-weight:800;letter-spacing:-2px;color:#02A8C3;">pick<span style="color:#024386;">us</span></span><p style="margin:5px 0 0;font-size:11px;letter-spacing:2px;color:#637c89;">RIDER PARTNER</p></td></tr>
<tr><td style="padding:32px;">
<span style="display:inline-block;padding:8px 14px;border-radius:20px;background:${pale};color:${accent};font-size:12px;font-weight:bold;letter-spacing:1px;">${approved ? 'REGISTRATION VERIFIED' : 'REGISTRATION REJECTED'}</span>
<h1 style="margin:22px 0 16px;font-size:30px;line-height:1.25;color:#024386;">${title}</h1>
<p style="margin:0 0 12px;font-size:16px;line-height:1.7;">Hello ${escapeHtml(name)},</p>
<p style="margin:0 0 24px;font-size:16px;line-height:1.7;color:#526c7a;">${summary}</p>
${approved ? '' : `<table role="presentation" width="100%" cellspacing="0" cellpadding="0"><tr><td style="padding:20px;background:${pale};border-left:4px solid ${accent};"><p style="margin:0 0 8px;font-size:12px;font-weight:bold;color:${accent};">REASON FOR REJECTION</p><p style="margin:0;font-size:15px;line-height:1.7;color:#52323b;overflow-wrap:anywhere;">${escapeHtml(detail).replace(/\r?\n/g, '<br>')}</p></td></tr></table>`}
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="margin-top:24px;"><tr><td style="padding:22px;background:#F2FBFC;border-radius:12px;"><p style="margin:0 0 8px;font-size:15px;font-weight:bold;color:#024386;">Your next step</p><p style="margin:0;font-size:15px;line-height:1.7;color:#526c7a;">${next}</p></td></tr></table>
<p style="margin:28px 0 0;font-size:15px;line-height:1.7;">Thank you,<br><strong>Pickus Rider Team</strong></p>
</td></tr><tr><td style="padding:20px 32px;background:#F2FBFC;border-top:1px solid #e7eff2;font-size:12px;line-height:1.7;color:#718691;">This is an account verification update from Pickus Rider.<br>Need help? Use Help & support in the rider app.</td></tr>
</table></td></tr></table></body></html>`,
  };
}
