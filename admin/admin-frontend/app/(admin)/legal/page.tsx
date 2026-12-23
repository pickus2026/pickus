"use client";
import { useState } from "react";
import { useQuery, useMutation } from "@tanstack/react-query";
import { api, type Admin } from "../../../lib/api";
import { Guard, ErrorMessage } from "../../../components/shell";

type Document = { id: string; content: string; visible: boolean };
export default function Page() {
  return <Guard permission="app-content.view"><Editor /></Guard>;
}
function Editor() {
  const query = useQuery({ queryKey: ["legal"], queryFn: () => api<Document[]>("/admin/legal") });
  const me = useQuery({ queryKey: ["me"], queryFn: () => api<Admin>("/auth/me") });
  return <section className="stack"><header className="page-heading"><div><h1>Privacy policy & disclaimer</h1><p>Edit the text shown in the rider app and control its visibility.</p></div></header><ErrorMessage error={query.error} />{query.isPending && <p>Loading documents…</p>}{query.data?.map(d => <DocumentEditor key={d.id} document={d} canManage={!!me.data?.permissions.includes("app-content.manage")} />)}</section>;
}
function DocumentEditor({ document, canManage }: { document: Document; canManage: boolean }) {
  const [content, setContent] = useState(document.content);
  const [visible, setVisible] = useState(document.visible);
  const [saved, setSaved] = useState(false);
  const save = useMutation({ mutationFn: () => api(`/admin/legal/${document.id}`, { method: "PUT", body: JSON.stringify({ content, visible }) }), onSuccess: () => setSaved(true) });
  return <form className="card stack" onSubmit={e => { e.preventDefault(); save.mutate(); }}>
    <h2>{document.id === "privacy" ? "Privacy policy" : "Disclaimer"}</h2>
    <label><input type="checkbox" checked={visible} disabled={!canManage || save.isPending} onChange={e => { setVisible(e.target.checked); setSaved(false); }} /> Show in rider app</label>
    <label>Document text<textarea rows={16} required maxLength={50000} value={content} disabled={!canManage || save.isPending} onChange={e => { setContent(e.target.value); setSaved(false); }} style={{ width: "100%", padding: 16, whiteSpace: "pre-wrap", font: "inherit" }} /></label>
    <p className="muted">Visibility and text changes take effect after saving. Hidden documents are removed from app Settings. Complete company details before publishing.</p>
    <ErrorMessage error={save.error} />{saved && <p role="status">Saved successfully.</p>}
    {canManage && <button className="btn" disabled={save.isPending || !content.trim()}>{save.isPending ? "Saving…" : "Save changes"}</button>}
  </form>;
}
