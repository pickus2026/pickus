"use client";
import { useState } from "react";
import { FileText, Check, X, UserRoundMinus, UserRoundCheck, ChevronLeft, ChevronRight } from "lucide-react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api, type Admin } from "../../../lib/api";
import { DocumentPreview } from "../../../components/document-preview";
import { Guard } from "../../../components/shell";

import { CaptainAvailability } from "../../../features/captain-status-controls";

type Captain = { id: string; name: string; phone: string; email: string; city: string; active: boolean; online: boolean; kyc: Record<string, string>; vehicle: Record<string, string> };
export default function Page() { return <Guard permission="captains.view"><Captains /></Guard>; }
function Captains() {
  const client = useQueryClient();
  const [preview, setPreview] = useState<{ captainId: string; documentId: string; title: string } | null>(null);
  const [page, setPage] = useState(1), [error, setError] = useState("");
  const me = useQuery({ queryKey: ["me"], queryFn: () => api<Admin>("/auth/me") });
  const data = useQuery({ queryKey: ["app-riders", page], queryFn: () => api<{ rows: Captain[]; total: number }>(`/admin/captains?page=${page}`) });
  const update = useMutation({ mutationFn: ({ id, ...body }: { id: string; active?: boolean; kycStatus?: string }) => api(`/admin/captains/${id}`, { method: "PATCH", body: JSON.stringify(body) }), onSuccess: () => client.invalidateQueries({ queryKey: ["app-riders"] }) });
  const canManage = !!me.data && (me.data.superAdmin || me.data.permissions.includes("captains.manage"));
  return <section className="stack"><h1>App riders</h1><p>Accounts registered in the Rider app. Review all documents before approving KYC.</p>
    {(data.error || update.error || error) && <p role="alert" className="error">{data.error?.message || update.error?.message || error}</p>}
    {data.isPending && <p>Loading riders…</p>}
    <div className="card" style={{ overflowX: "auto" }}><table><thead><tr><th>Rider</th><th>City / vehicle</th><th>Status</th><th>Documents</th><th>Actions</th></tr></thead><tbody>
      {data.data?.rows.map(c => <tr key={c.id}><td>{c.name || "Registration in progress"}<br /><a href={'tel:' + c.phone}>{c.phone}</a><br /><a href={'mailto:' + c.email}>{c.email}</a></td><td>{c.city}<br />{c.vehicle.plate || "No vehicle"}</td><td>{c.online && c.active ? "Online" : "Offline"}<br />KYC: {c.kyc.status || "Not submitted"}</td><td><div className="button-group">{canManage && ["identityId", "identityBackId", "licenceId", "licenceBackId", "vehicleRcId", "vehicleRcBackId", "selfieId"].map(key => c.kyc[key] && <button className="btn rider-document-button" key={key} onClick={() => setPreview({ captainId: c.id, documentId: c.kyc[key], title: `${c.name || "Rider"} — ${{ identityId: "Identity front", identityBackId: "Identity back", licenceId: "Licence front", licenceBackId: "Licence back", vehicleRcId: "RC front", vehicleRcBackId: "RC back", selfieId: "Selfie" }[key]}` })}><FileText size={14} aria-hidden="true" />{({ identityId: "Identity front", identityBackId: "Identity back", licenceId: "Licence front", licenceBackId: "Licence back", vehicleRcId: "RC front", vehicleRcBackId: "RC back", selfieId: "Selfie" } as Record<string,string>)[key]}</button>)}</div></td><td>{canManage && <CaptainAvailability captain={c} />}{canManage && <div className="button-group"><button className="btn rider-approve-button" disabled={update.isPending || c.kyc.status !== "submitted"} onClick={() => update.mutate({ id: c.id, kycStatus: "approved" })}><Check size={15} aria-hidden="true" />Approve KYC</button><button className="btn rider-reject-button" disabled={update.isPending} onClick={() => update.mutate({ id: c.id, kycStatus: "rejected" })}><X size={15} aria-hidden="true" />Reject KYC</button><button className={c.active ? "btn rider-deactivate-button" : "btn rider-activate-button"} disabled={update.isPending} onClick={() => update.mutate({ id: c.id, active: !c.active })}>{c.active ? <UserRoundMinus size={15} aria-hidden="true" /> : <UserRoundCheck size={15} aria-hidden="true" />}{c.active ? "Disable account" : "Enable account"}</button></div>}</td></tr>)}
    </tbody></table>{data.data?.rows.length === 0 && <p>No app riders yet.</p>}</div>
    <div className="pagination"><button className="btn" disabled={page === 1} onClick={() => setPage(page - 1)}><ChevronLeft size={15} aria-hidden="true" />Previous</button> Page {page} <button className="btn" disabled={!data.data || page * 50 >= data.data.total} onClick={() => setPage(page + 1)}>Next<ChevronRight size={15} aria-hidden="true" /></button></div>
    {preview && <DocumentPreview key={preview.documentId} selection={preview} onClose={() => setPreview(null)} />}
  </section>;
}
