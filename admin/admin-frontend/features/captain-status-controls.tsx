"use client";
import { useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { api } from "../lib/api";

export function CaptainAvailability({ captain }: { captain: { id: string; name: string; online: boolean; active: boolean } }) {
  const client = useQueryClient();
  const [editing, setEditing] = useState(false);
  const [reason, setReason] = useState("");
  const save = useMutation({
    mutationFn: () => api(`/admin/captains/${captain.id}/availability`, { method: "PATCH", body: JSON.stringify({ online: !captain.online, expectedOnline: captain.online, reason }) }),
    onSuccess: () => { setEditing(false); setReason(""); void client.invalidateQueries({ queryKey: ["app-riders"] }); },
    onError: () => { void client.invalidateQueries({ queryKey: ["app-riders"] }); },
  });
  return <div className="stack">
    <button type="button" className="btn" disabled={!captain.active || save.isPending} onClick={() => setEditing(true)}>Set {captain.online ? "Offline" : "Online"}</button>
    {editing && <form className="stack" onSubmit={e => { e.preventDefault(); save.mutate(); }}>
      <strong>{captain.name}: {captain.online ? "Online → Offline" : "Offline → Online"}</strong>
      <label>Reason<input required minLength={5} maxLength={500} value={reason} onChange={e => setReason(e.target.value)} disabled={save.isPending} /></label>
      <div className="button-group"><button disabled={save.isPending || reason.trim().length < 5}>Confirm availability</button><button type="button" className="btn" disabled={save.isPending} onClick={() => setEditing(false)}>Cancel</button></div>
    </form>}
    {save.error && <p className="error" role="alert">{save.error.message}</p>}
  </div>;
}

export type ManagedOrder = { id: string; externalOrderId: string; environment: string; status: string; version: number; captainId: string | null; captain?: { name?: string; phone?: string }; pickupAt?: string | null };
const transitions: Record<string, string[]> = { accepted: ["at_pickup", "failed"], at_pickup: ["picked_up", "failed"], picked_up: ["at_delivery"], at_delivery: ["delivered", "failed"], failed: ["return_requested"], return_requested: ["returned"] };
const labels: Record<string, string> = { at_pickup: "Arrived at pickup", picked_up: "Picked up", at_delivery: "Arrived at delivery", delivered: "Delivered", failed: "Failed", return_requested: "Return requested", returned: "Returned" };
export function OrderStatusControl({ order }: { order: ManagedOrder }) {
  const client = useQueryClient();
  const [editing, setEditing] = useState(false);
  const [action, setAction] = useState("");
  const [reason, setReason] = useState("");
  const options = order.status === "failed" && !order.pickupAt ? [] : transitions[order.status] ?? [];
  const save = useMutation({
    mutationFn: async () => {
      const nextStatus = action;
      const updated = await api<{ status: string }>(`/admin/delivery/orders/${order.id}/status`, { method: "PATCH", body: JSON.stringify({
        captainId: order.captainId, environment: order.environment, expectedVersion: order.version, action: nextStatus, reason: reason.trim(),
        ...(nextStatus === "failed" ? { failureReason: order.pickupAt ? "customer_not_reachable" : "rider_cancelled" } : {}),
      }) });
      if (updated.status !== nextStatus) throw new Error("The server did not confirm the selected status. Refresh the order and try again.");
      const fresh = await api<{ orders: ManagedOrder[] }>("/admin/delivery", { cache: "no-store" });
      if (fresh.orders.find(item => item.id === order.id)?.status !== nextStatus)
        throw new Error("The order still shows its previous status after saving. Refresh the page and check the backend connection.");
      return fresh;
    },
    onSuccess: fresh => { client.setQueryData<{ orders: ManagedOrder[] }>(["app-deliveries"], previous => previous ? { ...previous, orders: fresh.orders } : fresh); setEditing(false); setAction(""); setReason(""); void client.invalidateQueries({ queryKey: ["app-riders"] }); },
    onError: () => { void client.invalidateQueries({ queryKey: ["app-deliveries"] }); },
  });
  if (!order.captainId || !options.length) return null;
  return <div className="stack">
    <button type="button" className="btn" onClick={() => setEditing(true)}>Change status</button>
    {editing && <form className="stack" onSubmit={e => { e.preventDefault(); save.mutate(); }}>
      <strong>{order.captain?.name || order.captainId} — {order.externalOrderId}</strong>
      <label>Next status<select required value={action} disabled={save.isPending} onChange={e => setAction(e.target.value)}><option value="">Select status</option>{options.map(value => <option key={value} value={value}>{labels[value]}</option>)}</select></label>
      <label>Reason (required, at least 5 characters)<textarea required minLength={5} maxLength={500} value={reason} disabled={save.isPending} onChange={e => setReason(e.target.value)} aria-describedby="order-status-reason-help" /></label>
      <p id="order-status-reason-help">Enter why you are confirming this stage. The status changes after you submit the confirmation below.</p>
      <p>This records an admin confirmation without rider GPS or photo proof. Confirm the actual delivery stage with the rider before saving.</p>
      <div className="button-group"><button disabled={save.isPending || !options.includes(action) || reason.trim().length < 5}>{save.isPending ? "Saving..." : !options.includes(action) ? "Select next status" : reason.trim().length < 5 ? "Enter reason to confirm" : "Confirm status change"}</button><button className="btn" type="button" disabled={save.isPending} onClick={() => setEditing(false)}>Cancel</button></div>
    </form>}
    {save.error && <p className="error" role="alert">{save.error.message}</p>}
  </div>;
}
