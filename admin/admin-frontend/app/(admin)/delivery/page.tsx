"use client";
import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api, type Admin } from "../../../lib/api";
import { Guard } from "../../../components/shell";
import { CreateAppOrder } from "../../../features/create-app-order";
import { PricingForm, type DeliveryPricing } from "../../../features/delivery-pricing";

import { OrderStatusControl, type ManagedOrder } from "../../../features/captain-status-controls";
import { DeliveryOrderDetails } from "../../../features/delivery-order-details";

type Order = ManagedOrder & { id: string; externalOrderId: string; environment: string; status: string; captainId: string | null; failureReason: string | null; createdAt: string; assignmentDeadline?: string; quote?: { farePaise: number; captainFeePaise: number; incentivePaise: number } };
type Dispatch = { environment: string; radiusEnabled: boolean; radiusMeters: number };
export default function Page() { return <Guard permission="delivery.view"><Deliveries /></Guard>; }

function RadiusForm({ settings, canManage }: { settings: Dispatch; canManage: boolean }) {
  const client = useQueryClient();
  const [draft, setDraft] = useState<{ enabled: boolean; meters: string } | null>(null);
  const [saved, setSaved] = useState(false);
  const enabled = draft?.enabled ?? settings.radiusEnabled;
  const meters = draft?.meters ?? String(settings.radiusMeters);
  const save = useMutation({
    mutationFn: () => api<Dispatch>(`/admin/delivery/dispatch/${settings.environment}`, {
      method: "PUT", body: JSON.stringify({ radiusEnabled: enabled, radiusMeters: Number(meters) }),
    }),
    onSuccess: async () => {
      setDraft(null); setSaved(true);
      void client.invalidateQueries({ queryKey: ["app-deliveries"] });
    },
  });
  return <form className="card stack" onSubmit={event => { event.preventDefault(); setSaved(false); save.mutate(); }}>
    <h3>{settings.environment === "live" ? "Live deliveries" : "Test deliveries"}</h3>
    <p>Saved: {settings.radiusEnabled ? `Within ${settings.radiusMeters / 1000} km of pickup` : "Distance filter off"}</p>
    <fieldset disabled={!canManage || save.isPending} className="stack">
      <label><input type="checkbox" checked={enabled} onChange={event => { setSaved(false); setDraft({ enabled: event.target.checked, meters }); }} /> Only offer orders to nearby riders</label>
      <label>Pickup radius (metres)
        <input aria-label={`${settings.environment} pickup radius in metres`} type="number" required min="100" max="100000" step="1" value={meters}
          onChange={event => { setSaved(false); setDraft({ enabled, meters: event.target.value }); }} />
      </label>
      <p>{enabled ? `${Number(meters) / 1000} km straight-line distance. Fresh GPS with accuracy within 200 metres is required.` : "All otherwise eligible online riders with fresh GPS can see new orders, regardless of distance. Location access is still required."}</p>
      {canManage && <button type="submit" disabled={save.isPending}>{save.isPending ? "Saving..." : "Save radius settings"}</button>}
    </fieldset>
    {save.error && <p className="error" role="alert">{save.error.message}</p>}
    {saved && <p role="status">Radius settings saved.</p>}
  </form>;
}

function Deliveries() {
  const [panel, setPanel] = useState("orders");
  const [selectedOrderId, setSelectedOrderId] = useState<string | null>(null);
  const data = useQuery({ queryKey: ["app-deliveries"], queryFn: () => api<{ orderEnvironment?: "test" | "live"; orders: Order[]; dispatch: Dispatch[]; pricing: DeliveryPricing[] }>("/admin/delivery"), refetchInterval: panel === "orders" ? 30000 : false });
  const me = useQuery({ queryKey: ["me"], queryFn: () => api<Admin>("/auth/me") });
  const canManage = !!me.data && (me.data.superAdmin || me.data.permissions.includes("delivery.manage"));
  const orders = data.data?.orders ?? [];
  const orderEnvironment = data.data?.orderEnvironment;
  const orderPricing = data.data?.pricing.find(item => item.environment === orderEnvironment);
  return <section className="stack">
    <header className="page-heading"><div><span className="eyebrow">Operations</span><h1>Orders & deliveries</h1><p>Bookings and delivery controls for your rider app.</p></div></header>
    <div className="delivery-tabs" aria-label="Delivery sections">{[["orders", "Recent orders"], ...(canManage ? [["create", "Create order"]] : []), ["pricing", "Fares & incentives"], ["radius", "Pickup radius"]].map(([key, label]) => <button key={key} type="button" aria-pressed={panel === key} onClick={() => setPanel(key)}>{label}</button>)}</div>

    {panel === "create" && <p className="notice">To receive an order on your phone: sign in with an approved rider account, enable GPS, go online, and stay within the pickup radius.</p>}
    <div hidden={panel !== "create"}>{canManage && <CreateAppOrder environment={orderEnvironment} pricingReady={!orderEnvironment || (!!orderPricing?.enabled && !!orderPricing.taxIncluded)} onConfigurePricing={() => setPanel("pricing")} />}</div>
    {data.error && <p className="error" role="alert">{data.error.message}</p>}
    {data.isPending && <p>Loading deliveries...</p>}
    <section hidden={panel !== "radius"}><div className="stack"><h2>Rider pickup radius</h2>
    <p>Default: 5,000 metres (5 km). Changes apply to new offers and acceptance; assigned deliveries continue. Test and live settings are separate.</p>
    <div className="settings-grid">{data.data?.dispatch.map(settings => <RadiusForm key={settings.environment} settings={settings} canManage={canManage} />)}</div></div></section>
    <section hidden={panel !== "pricing"}><div className="stack"><h2>Fares & incentives</h2>
    <p>Quotes use the saved rate for their environment. Test and live pricing are separate.{orderEnvironment && ` New app orders use ${orderEnvironment} pricing.`}</p>
    <div className="settings-grid">{(["live", "test"] as const).map(environment => <PricingForm key={environment} environment={environment}
      pricing={data.data?.pricing.find(item => item.environment === environment)} canManage={canManage} />)}</div></div></section>
    {panel === "orders" && selectedOrderId && <DeliveryOrderDetails id={selectedOrderId} onClose={() => setSelectedOrderId(null)} />}
    <div hidden={panel !== "orders"} className="card"><h2>Recent bookings</h2><div className="table-wrap"><table className="responsive-table"><thead><tr><th>Booking</th><th>Environment</th><th>Rider</th><th>Status</th><th>Total fare</th><th>Rider earnings</th><th>Commission</th><th>Created</th><th>Offer expires</th><th>Actions</th></tr></thead><tbody>{orders.map(o => <tr key={o.id}><td data-label="Booking"><button type="button" className="booking-detail-link" onClick={() => setSelectedOrderId(o.id)}><strong>{o.externalOrderId}</strong><br /><small>{o.id}</small></button></td><td data-label="Environment">{o.environment}</td><td data-label="Rider">{o.captain?.name || o.captainId || "Unassigned"}{o.captain?.phone && <><br />{o.captain.phone}</>}</td><td data-label="Status"><span className="badge">{o.status.replaceAll("_", " ")}</span>{o.failureReason && <><br />{o.failureReason}</>}</td><td data-label="Total fare">{o.quote ? `₹${(o.quote.farePaise / 100).toFixed(2)}` : "—"}</td><td data-label="Rider earnings">{o.quote ? <>{`₹${(o.quote.captainFeePaise / 100).toFixed(2)}`}{o.quote.incentivePaise > 0 && <><br /><small>Includes ₹{(o.quote.incentivePaise / 100).toFixed(2)} incentive</small></>}</> : "—"}</td><td data-label="Commission">{o.quote ? `₹${((o.quote.farePaise + o.quote.incentivePaise - o.quote.captainFeePaise) / 100).toFixed(2)}` : "—"}</td><td data-label="Created">{new Date(o.createdAt).toLocaleString()}</td><td data-label="Offer expires">{o.status === "requested" && o.assignmentDeadline ? new Date(o.assignmentDeadline).toLocaleString() : "—"}</td><td data-label="Actions">{canManage && <OrderStatusControl key={`${o.id}:${o.version}`} order={o} />}</td></tr>)}</tbody></table></div>{orders.length === 0 && <p>No bookings yet.</p>}</div>
  </section>;
}
