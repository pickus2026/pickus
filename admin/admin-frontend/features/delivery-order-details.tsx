"use client";
import { useQuery } from "@tanstack/react-query";
import { api } from "../lib/api";

type Address = { name?: string; phone?: string; address?: string; area?: string; plusCode?: string; latitude?: number; longitude?: number };
type Event = { type: string; status: string; version: number; at: string; arrivalStage: string | null; message: string | null };
type Detail = { id: string; externalOrderId: string; environment: string; status: string; pickup: Address; dropoff: Address;
  captain: { name?: string; phone?: string; vehicleNumber?: string } | null; captainId: string | null;
  createdAt: string; updatedAt: string; assignmentDeadline: string; pickupAt: string | null; deliveredAt: string | null;
  failureReason: string | null; quote: { distanceMeters: number; distanceSource: string; durationSeconds: number; farePaise: number; captainFeePaise: number; incentivePaise: number };
  photos: { stage: string; createdAt: string }[]; events: Event[] };
const when = (value?: string | null) => value ? new Date(value).toLocaleString() : "—";
const label = (value: string) => value.replaceAll("_", " ");

function Stop({ title, point }: { title: string; point: Address }) {
  return <div className="card stack"><h3>{title}</h3><p><strong>{point.name || "—"}</strong>{point.phone && <> · {point.phone}</>}</p>
    <p>{point.address || "—"}{point.area && <>, {point.area}</>}</p>
    <p>Plus Code: {point.plusCode || "—"}</p>
    {point.latitude != null && point.longitude != null && <p>Coordinates: {point.latitude}, {point.longitude}</p>}
  </div>;
}

export function DeliveryOrderDetails({ id, onClose }: { id: string; onClose: () => void }) {
  const detail = useQuery({ queryKey: ["delivery-order", id], queryFn: () => api<Detail>(`/admin/delivery/orders/${id}`), refetchInterval: 30000 });
  const order = detail.data;
  return <section className="card stack" aria-label="Booking details">
    <div className="button-group"><h2 style={{ marginRight: "auto" }}>Booking details</h2><button className="btn" type="button" onClick={onClose}>Close</button></div>
    {detail.isPending && <p>Loading booking...</p>}
    {detail.error && <p className="error" role="alert">{detail.error.message}</p>}
    {order && <>
      <p><strong>{order.externalOrderId}</strong> · {order.id} · {order.environment} · <span className="badge">{label(order.status)}</span></p>
      <div className="settings-grid"><Stop title="Pickup · shop" point={order.pickup} /><Stop title="Dropoff · customer" point={order.dropoff} /></div>
      <div className="settings-grid">
        <div className="card stack"><h3>Rider assignment</h3><p>{order.captain?.name || "Unassigned"}{order.captain?.phone && <> · {order.captain.phone}</>}</p>
          <p>Vehicle: {order.captain?.vehicleNumber || "—"}</p><p>Rider ID: {order.captainId || "—"}</p>
          <p>Assigned: {when(order.events.find(event => event.type === "rider_assigned")?.at)}</p></div>
        <div className="card stack"><h3>Delivery times</h3><p>Created: {when(order.createdAt)}</p><p>Reached shop: {when(order.events.find(event => event.arrivalStage === "shop")?.at)}</p>
          <p>Picked up: {when(order.pickupAt)}</p><p>Reached customer: {when(order.events.find(event => event.arrivalStage === "customer")?.at)}</p>
          <p>Delivered: {when(order.deliveredAt)}</p><p>Last updated: {when(order.updatedAt)}</p></div>
      </div>
      <div className="card stack"><h3>Fare & route</h3><p>Total fare: ₹{(order.quote.farePaise / 100).toFixed(2)} · Rider earnings: ₹{(order.quote.captainFeePaise / 100).toFixed(2)}</p>
        <p>Shop to customer: {(order.quote.distanceMeters / 1000).toFixed(2)} km · {Math.ceil(order.quote.durationSeconds / 60)} min estimate · {label(order.quote.distanceSource)}</p>
        {order.failureReason && <p>Failure reason: {label(order.failureReason)}</p>}</div>
      <div className="card stack"><h3>Progress</h3>{order.events.length ? <ol>{order.events.map(event => <li key={event.version}>{when(event.at)} · {label(event.status)}{event.message && <> · {event.message}</>}</li>)}</ol> : <p>No progress events yet.</p>}
        {order.photos.length > 0 && <p>Proof photos recorded: {order.photos.map(photo => `${label(photo.stage)} (${when(photo.createdAt)})`).join(", ")}</p>}</div>
    </>}
  </section>;
}
