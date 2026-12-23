"use client";
import Link from "next/link";
import { Users, Radio, ShieldCheck, Package, Truck, CheckCircle2, ArrowUpRight, Headphones, SlidersHorizontal } from "lucide-react";
import { useQuery } from "@tanstack/react-query";
import { api, type Admin } from "../lib/api";
import { ErrorMessage } from "../components/shell";

type Rider = { id: string; online: boolean; active: boolean; kyc: { status?: string } };
type Order = { id: string; externalOrderId: string; status: string; environment: string; captainId: string | null };
export function OperationsDashboard() {
  const me = useQuery({ queryKey: ["me"], queryFn: () => api<Admin>("/auth/me") });
  const can = (permission: string) => !!me.data && (me.data.superAdmin || me.data.permissions.includes(permission));
  const riders = useQuery({
    queryKey: ["operations-riders"], enabled: can("captains.view"),
    queryFn: async () => {
      const first = await api<{ rows: Rider[]; total: number }>("/admin/captains?page=1");
      const rows = [...first.rows];
      for (let page = 2; rows.length < first.total; page++) {
        const next = await api<{ rows: Rider[]; total: number }>(`/admin/captains?page=${page}`);
        if (!next.rows.length) break;
        rows.push(...next.rows);
      }
      return { rows, total: first.total };
    }, refetchInterval: 30000,
  });
  const deliveries = useQuery({
    queryKey: ["operations-deliveries"], enabled: can("delivery.view"),
    queryFn: () => api<{ orders: Order[] }>("/admin/delivery"), refetchInterval: 10000,
  });
  const orders = deliveries.data?.orders.filter(order => order.environment === "live" && !order.externalOrderId.startsWith("demo:"));
  const stats = [
    { label: "Registered riders", value: riders.data?.total, href: "/captains" },
    { label: "Online riders", value: riders.data?.rows.filter(rider => rider.active && rider.online).length, href: "/captains" },
    { label: "Pending KYC reviews", value: riders.data?.rows.filter(rider => rider.kyc.status === "submitted").length, href: "/captains" },
    { label: "Recent live deliveries", value: orders?.length, href: "/delivery" },
    { label: "Active in recent deliveries", value: orders?.filter(order => ["requested", "accepted", "at_pickup", "picked_up", "at_delivery", "return_requested"].includes(order.status)).length, href: "/delivery" },
    { label: "Completed in recent deliveries", value: orders?.filter(order => order.status === "delivered").length, href: "/delivery" },
  ];
  const icons = [Users, Radio, ShieldCheck, Package, Truck, CheckCircle2];
  return <section className="stack">
    <header className="page-heading">
      <div><span className="eyebrow">Your operations, at a glance</span><h1>Operations overview</h1><p>Manage your riders, follow deliveries, and keep things moving.</p></div>
      {can("delivery.manage") && <Link className="btn" href="/delivery">Manage orders <ArrowUpRight size={16} /></Link>}
    </header>
    <ErrorMessage error={riders.error} /><ErrorMessage error={deliveries.error} />
    <div className="stats dashboard-stats">{stats.map((stat, index) => {
      const Icon = icons[index];
      const permitted = can(index < 3 ? "captains.view" : "delivery.view");
      const content = <><div className="metric-top"><span>{stat.label}</span><span className="metric-icon"><Icon size={17} /></span></div><strong>{stat.value ?? "?"}</strong><small>{index < 3 ? "Rider app records" : "Latest 50 bookings ? live only"}</small></>;
      return permitted ? <Link className="card stat metric-card" href={stat.href} key={stat.label}>{content}</Link> : <div className="card stat metric-card" key={stat.label}>{content}</div>;
    })}</div>
    <div className="dashboard-grid">
      <section className="card stack">
        <div className="panel-heading"><h2>Recent live deliveries</h2>{can("delivery.view") && <Link href="/delivery">View all ?</Link>}</div>
        {!can("delivery.view") ? <p className="muted">Your role does not include delivery access.</p> : deliveries.isPending ? <div className="skeleton" aria-label="Loading deliveries" /> : deliveries.error ? <p className="muted">Delivery records are unavailable. Try refreshing the page.</p> : orders?.length === 0 ? <div className="empty-panel"><Package size={32} /><h3>No live deliveries yet</h3><p>New live orders will appear here once they are created in your app.</p><Link href="/delivery" className="btn secondary">Open orders</Link></div> : <div className="table-wrap"><table className="responsive-table"><thead><tr><th>Order reference</th><th>Status</th><th>Assigned rider</th></tr></thead><tbody>{orders?.map(order => <tr key={order.id}><td data-label="Order reference"><strong>{order.externalOrderId}</strong></td><td data-label="Status"><span className="badge">{order.status.replaceAll("_", " ")}</span></td><td data-label="Assigned rider">{order.captainId ?? "Unassigned"}</td></tr>)}</tbody></table></div>}
        <p className="dashboard-note">Live orders from the latest 50 bookings. Test orders are excluded. A dash means data is unavailable or outside your permissions.</p>
      </section>
      <aside className="card"><span className="eyebrow">Workspace</span><h2>Quick access</h2>
        {can("captains.view") && <Link className="quick-link" href="/captains"><Users size={19} /><span>Rider management<small>Review KYC and rider availability</small></span><ArrowUpRight size={15} /></Link>}
        {can("delivery.view") && <Link className="quick-link" href="/delivery"><SlidersHorizontal size={19} /><span>Delivery controls<small>Orders, fares, incentives and radius</small></span><ArrowUpRight size={15} /></Link>}
        {can("support.view") && <Link className="quick-link" href="/captain-support"><Headphones size={19} /><span>Rider support<small>Review and resolve app tickets</small></span><ArrowUpRight size={15} /></Link>}
      </aside>
    </div>
  </section>;
}
