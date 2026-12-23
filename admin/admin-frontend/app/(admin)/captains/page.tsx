"use client";
import { useState } from "react";
import { FileText, Check, X, UserRoundMinus, UserRoundCheck, ChevronLeft, ChevronRight } from "lucide-react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api, type Admin } from "../../../lib/api";
import { DocumentPreview } from "../../../components/document-preview";
import { Guard } from "../../../components/shell";

import { CaptainAvailability } from "../../../features/captain-status-controls";

type Captain = { dispatchLocationStatus?: "missing" | "inaccurate" | "stale" | "ready"; locationUpdatedAt?: string | null; id: string; name: string; phone: string; email: string; city: string; active: boolean; online: boolean; kyc: Record<string, string>; vehicle: Record<string, string>; settings?: { bankAccount?: { accountHolderName: string; accountNumber: string; ifscCode: string } } };
export default function Page() { return <Guard permission="captains.view"><Captains /></Guard>; }
function Captains() {
  const client = useQueryClient();
  const [rejecting, setRejecting] = useState<Captain | null>(null);
  const [reason, setReason] = useState("");
  const [preview, setPreview] = useState<{ captainId: string; documentId: string; title: string } | null>(null);
  const [page, setPage] = useState(1), [error, setError] = useState("");
  const me = useQuery({ queryKey: ["me"], queryFn: () => api<Admin>("/auth/me") });
  const data = useQuery({ queryKey: ["app-riders", page], queryFn: () => api<{ rows: Captain[]; total: number }>(`/admin/captains?page=${page}`) });
  const update = useMutation({ mutationFn: ({ id, ...body }: { id: string; active?: boolean; kycStatus?: string; reason?: string }) => api<{ emailDelivery?: string }>(`/admin/captains/${id}`, { method: "PATCH", body: JSON.stringify(body) }), onSuccess: result => { setError(result.emailDelivery && result.emailDelivery !== "sent" ? "Review saved, but email was not sent. Check SMTP configuration and submit the review again to retry." : ""); return client.invalidateQueries({ queryKey: ["app-riders"] }); } });
  const canManage = !!me.data && (me.data.superAdmin || me.data.permissions.includes("captains.manage"));
  return <section className="stack"><h1>App riders</h1><p>Accounts registered in the Rider app. Review all documents before approving KYC.</p>
    {(data.error || update.error || error) && <p role="alert" className="error">{data.error?.message || update.error?.message || error}</p>}
    {data.isPending && <p>Loading riders…</p>}
    <div className="card"><div className="table-wrap"><table className="responsive-table"><thead><tr><th>Rider</th><th>City / vehicle</th><th>Status</th><th>Documents</th><th>Bank account</th><th>Actions</th></tr></thead><tbody>
      {data.data?.rows.map(c => <tr key={c.id}><td data-label="Rider"><strong>{c.name || "Registration in progress"}</strong><br /><a href={'tel:' + c.phone}>{c.phone}</a><br /><a href={'mailto:' + c.email}>{c.email}</a></td><td data-label="City / vehicle">{c.city || "—"}<br />{c.vehicle.plate || "No vehicle"}</td><td data-label="Status">{c.online && c.active ? "Online" : "Offline"}<br />{c.dispatchLocationStatus && <p style={{ color: c.dispatchLocationStatus === "ready" ? "#157347" : "#b42336", margin: "4px 0" }}>GPS: {{ ready: "Ready", missing: "No location - open Rider app and enable GPS", inaccurate: "Enable precise location", stale: "Location expired - refresh in Rider app" }[c.dispatchLocationStatus]}</p>}KYC: {c.kyc.status === "approved" ? "Verified" : c.kyc.status || "Not submitted"}{c.kyc.reason && <p style={{ margin: "4px 0 0" }}>Reason: {c.kyc.reason}</p>}</td><td data-label="Documents"><div className="button-group">{canManage && ["identityId", "identityBackId", "licenceId", "licenceBackId", "vehicleRcId", "vehicleRcBackId", "selfieId"].map(key => c.kyc[key] && <button className="btn rider-document-button" key={key} onClick={() => setPreview({ captainId: c.id, documentId: c.kyc[key], title: `${c.name || "Rider"} — ${{ identityId: "Identity front", identityBackId: "Identity back", licenceId: "Licence front", licenceBackId: "Licence back", vehicleRcId: "RC front", vehicleRcBackId: "RC back", selfieId: "Selfie" }[key]}` })}><FileText size={14} aria-hidden="true" />{({ identityId: "Identity front", identityBackId: "Identity back", licenceId: "Licence front", licenceBackId: "Licence back", vehicleRcId: "RC front", vehicleRcBackId: "RC back", selfieId: "Selfie" } as Record<string,string>)[key]}</button>)}</div></td><td data-label="Bank account">{c.settings?.bankAccount ? <dl className="bank-dl"><dt>Account holder</dt><dd>{c.settings.bankAccount.accountHolderName}</dd><dt>Account number</dt><dd style={{ whiteSpace: "nowrap", fontVariantNumeric: "tabular-nums" }}>{c.settings.bankAccount.accountNumber}</dd><dt>IFSC</dt><dd>{c.settings.bankAccount.ifscCode}</dd></dl> : <span>Not added</span>}</td><td data-label="Actions">{canManage && <CaptainAvailability captain={c} />}{canManage && <div className="button-group"><button className="btn rider-approve-button" disabled={update.isPending || c.kyc.status !== "submitted"} onClick={() => update.mutate({ id: c.id, kycStatus: "approved" })}><Check size={15} aria-hidden="true" />Approve KYC</button><button className="btn rider-reject-button" disabled={update.isPending} onClick={() => { setRejecting(c); setReason(""); }}><X size={15} aria-hidden="true" />Reject KYC</button><button className={c.active ? "btn rider-deactivate-button" : "btn rider-activate-button"} disabled={update.isPending} onClick={() => update.mutate({ id: c.id, active: !c.active })}>{c.active ? <UserRoundMinus size={15} aria-hidden="true" /> : <UserRoundCheck size={15} aria-hidden="true" />}{c.active ? "Disable account" : "Enable account"}</button></div>}</td></tr>)}
    </tbody></table></div>{data.data?.rows.length === 0 && <p>No app riders yet.</p>}</div>
    <div className="pagination"><button className="btn" disabled={page === 1} onClick={() => setPage(page - 1)}><ChevronLeft size={15} aria-hidden="true" />Previous</button> Page {page} <button className="btn" disabled={!data.data || page * 50 >= data.data.total} onClick={() => setPage(page + 1)}>Next<ChevronRight size={15} aria-hidden="true" /></button></div>
    {rejecting && <div className="card" role="region" aria-label="Reject rider registration">
      <h2>Reject {rejecting.name || "rider"}</h2>
      <form className="stack" onSubmit={event => { event.preventDefault(); if (reason.trim().length < 5) return; update.mutate({ id: rejecting.id, kycStatus: "rejected", reason: reason.trim() }, { onSuccess: () => setRejecting(null) }); }}>
        <label>Rejection reason<textarea required minLength={5} maxLength={1000} value={reason} disabled={update.isPending} onChange={event => setReason(event.target.value)} /></label>
        <p>This reason will be shown to the rider and included in their review email.</p>
        <div className="button-group"><button className="btn rider-reject-button" disabled={update.isPending || reason.trim().length < 5}>Confirm rejection</button><button className="btn" type="button" disabled={update.isPending} onClick={() => setRejecting(null)}>Cancel</button></div>
      </form>
    </div>}
    {preview && <DocumentPreview key={preview.documentId} selection={preview} onClose={() => setPreview(null)} />}
  </section>;
}
