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
    <div className="rider-list">
      {data.data?.rows.map(c => {
        const docs = ["identityId", "identityBackId", "licenceId", "licenceBackId", "vehicleRcId", "vehicleRcBackId", "selfieId"].filter(key => Boolean(c.kyc[key]));
        const docLabels: Record<string, string> = { identityId: "Identity front", identityBackId: "Identity back", licenceId: "Licence front", licenceBackId: "Licence back", vehicleRcId: "RC front", vehicleRcBackId: "RC back", selfieId: "Selfie" };
        const gpsText = c.dispatchLocationStatus ? { ready: "Ready", missing: "No location — open Rider app and enable GPS", inaccurate: "Enable precise location", stale: "Location expired — refresh in Rider app" }[c.dispatchLocationStatus] : null;
        return <article className="card rider-item" key={c.id}>
          <header className="rider-item-head">
            <div className="rider-identity">
              <h2>{c.name || "Registration in progress"}</h2>
              <div className="rider-meta">
                {c.phone && <a href={'tel:' + c.phone}>{c.phone}</a>}
                {c.email && <a href={'mailto:' + c.email}>{c.email}</a>}
                <span>{c.city || "No city"} · {c.vehicle.plate || "No vehicle"}</span>
              </div>
            </div>
            <div className="rider-badges">
              <span className={`badge ${c.online && c.active ? "" : "pending"}`}>{c.online && c.active ? "Online" : "Offline"}</span>
              <span className={`badge ${c.kyc.status === "approved" ? "" : "pending"}`}>KYC: {c.kyc.status === "approved" ? "Verified" : c.kyc.status || "Not submitted"}</span>
              {!c.active && <span className="badge rider-badge-disabled">Disabled</span>}
            </div>
          </header>
          {(gpsText || c.kyc.reason) && <div className="rider-alerts">
            {gpsText && <span className={c.dispatchLocationStatus === "ready" ? "rider-gps-ok" : "rider-gps-warn"}>GPS: {gpsText}</span>}
            {c.kyc.reason && <span className="muted">KYC note: {c.kyc.reason}</span>}
          </div>}
          <div className="rider-item-body">
            <section className="rider-section">
              <h3>Documents</h3>
              {canManage && docs.length > 0 ? <div className="rider-doc-grid">
                {docs.map(key => <button className="btn rider-document-button" key={key} onClick={() => setPreview({ captainId: c.id, documentId: c.kyc[key], title: `${c.name || "Rider"} — ${docLabels[key]}` })}><FileText size={13} aria-hidden="true" />{docLabels[key]}</button>)}
              </div> : <p className="muted">{docs.length > 0 ? `${docs.length} uploaded` : "No documents uploaded"}</p>}
            </section>
            <section className="rider-section">
              <h3>Bank account</h3>
              {c.settings?.bankAccount ? <dl className="bank-dl">
                <dt>Account holder</dt><dd>{c.settings.bankAccount.accountHolderName}</dd>
                <dt>Account number</dt><dd style={{ fontVariantNumeric: "tabular-nums" }}>{c.settings.bankAccount.accountNumber}</dd>
                <dt>IFSC</dt><dd>{c.settings.bankAccount.ifscCode}</dd>
              </dl> : <p className="muted">Not added</p>}
            </section>
            {canManage && <section className="rider-section">
              <h3>Actions</h3>
              <div className="rider-actions-stack">
                <CaptainAvailability captain={c} />
                <div className="button-group rider-action-buttons">
                  <button className="btn rider-approve-button" disabled={update.isPending || c.kyc.status !== "submitted"} onClick={() => update.mutate({ id: c.id, kycStatus: "approved" })}><Check size={14} aria-hidden="true" />Approve KYC</button>
                  <button className="btn rider-reject-button" disabled={update.isPending} onClick={() => { setRejecting(c); setReason(""); }}><X size={14} aria-hidden="true" />Reject KYC</button>
                  <button className={c.active ? "btn rider-deactivate-button" : "btn rider-activate-button"} disabled={update.isPending} onClick={() => update.mutate({ id: c.id, active: !c.active })}>{c.active ? <UserRoundMinus size={14} aria-hidden="true" /> : <UserRoundCheck size={14} aria-hidden="true" />}{c.active ? "Disable account" : "Enable account"}</button>
                </div>
              </div>
            </section>}
          </div>
        </article>;
      })}
      {data.data?.rows.length === 0 && <div className="card"><p className="muted">No app riders yet.</p></div>}
    </div>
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
