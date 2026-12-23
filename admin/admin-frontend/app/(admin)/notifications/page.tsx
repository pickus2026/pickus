"use client";
import { FilterToolbar } from "../../../components/filter-toolbar";
import Link from "next/link";
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import {
  Plus,
  Bell,
  Send,
  CalendarClock,
  MousePointerClick,
} from "lucide-react";
import { api, type Admin } from "../../../lib/api";
import { Guard, ErrorMessage } from "../../../components/shell";
import { TestDeviceForm } from "../../../features/notifications/test-device-form";
type Campaign = {
  id: string;
  name: string;
  title: string;
  application: string;
  status: string;
  scheduledAt: string | null;
  createdAt: string;
};
type Summary = {
  accepted: number;
  failed: number;
  opened: number;
  clicked: number;
  unknown: number;
  inbox: number;
  firebaseConfigured: boolean;
  storageConfigured: boolean;
  byStatus: { status: string; _count: number }[];
};
const time = (v: string) =>
  new Date(v).toLocaleString("en-IN", {
    timeZone: "Asia/Kolkata",
    dateStyle: "medium",
    timeStyle: "short",
  });
function Notifications() {
  const [page, setPage] = useState(1),
    [search, setSearch] = useState("");
  const me = useQuery<Admin>({ queryKey: ["me"] });
  const q = useQuery({
    queryKey: ["campaigns", page, search],
    queryFn: () =>
      api<{ rows: Campaign[]; total: number }>(
        `/admin/notifications?page=${page}&search=${encodeURIComponent(search)}`,
      ),
  });
  const summary = useQuery({
    queryKey: ["notification-summary"],
    queryFn: () => api<Summary>("/admin/notifications/summary"),
    enabled: me.data?.permissions.includes("notifications.analytics"),
  });
  return (
    <div className="stack">
      <div className="row between">
        <div>
          <h1>Notifications</h1>
          <p className="muted">
            Create announcements and manage your communication.
          </p>
        </div>
        {me.data?.permissions.includes("notifications.create") && (
          <Link className="btn" href="/notifications/new">
            <Plus size={16} />
            Create campaign
          </Link>
        )}
      </div>
      <ErrorMessage error={summary.error} />
      {me.data?.superAdmin && <TestDeviceForm />}
      {summary.data && (
        <>
          <div className="notice">
            Firebase:{" "}
            {summary.data.firebaseConfigured
              ? "configured, device testing required"
              : "pending configuration"}{" "}
            · Image storage:{" "}
            {summary.data.storageConfigured
              ? "configured, access testing required"
              : "pending configuration"}
            . Provider acceptance does not confirm delivery or reading.
          </div>
          <div
            className="stats"
            style={{
              gridTemplateColumns: "repeat(auto-fit,minmax(170px,1fr))",
            }}
          >
            {[
              {
                label: "Campaigns",
                value: summary.data.byStatus.reduce((n, s) => n + s._count, 0),
                icon: Bell,
              },
              {
                label: "Provider accepted",
                value: summary.data.accepted,
                icon: Send,
              },
              {
                label: "Scheduled",
                value:
                  summary.data.byStatus.find((s) => s.status === "SCHEDULED")
                    ?._count ?? 0,
                icon: CalendarClock,
              },
              {
                label: "Opened",
                value: summary.data.opened,
                icon: MousePointerClick,
              },
            ].map((s) => (
              <div className="card stat" key={s.label}>
                <div className="row between">
                  <span className="muted">{s.label}</span>
                  <span className="icon">
                    <s.icon size={17} />
                  </span>
                </div>
                <strong>{s.value}</strong>
              </div>
            ))}
          </div>
        </>
      )}
      <div className="card">
        <FilterToolbar
          search={{
            label: "Search campaigns",
            placeholder: "Search campaign name",
            value: search,
            change: (value) => { setSearch(value); setPage(1); },
          }}
          onClear={() => { setSearch(""); setPage(1); }}
        />
        <ErrorMessage error={q.error} />
        {q.isPending ? (
          <div className="skeleton" />
        ) : (
          <>
            <div className="table-wrap">
              <table className="responsive-table">
                <thead>
                  <tr>
                    <th>Campaign</th>
                    <th>Application</th>
                    <th>Status</th>
                    <th>Schedule (IST)</th>
                    <th>Action</th>
                  </tr>
                </thead>
                <tbody>
                  {q.data?.rows.map((c) => (
                    <tr key={c.id}>
                      <td data-label="Campaign">
                        <strong>{c.name}</strong>
                        <div className="muted">{c.title}</div>
                      </td>
                      <td data-label="Application">{c.application}</td>
                      <td data-label="Status">
                        <span
                          className={`badge ${c.status === "SENT" ? "" : "pending"}`}
                        >
                          {c.status.replaceAll("_", " ")}
                        </span>
                      </td>
                      <td data-label="Schedule (IST)">{c.scheduledAt ? time(c.scheduledAt) : "—"}</td>
                      <td data-label="Action">
                        <Link
                          className="btn secondary"
                          href={`/notifications/${c.id}`}
                        >
                          View campaign
                        </Link>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            {!q.data?.rows.length && (
              <div
                className="stack"
                style={{ padding: "40px 0", textAlign: "center" }}
              >
                <h2>No campaigns found</h2>
                <p className="muted">
                  Create your first draft to prepare an announcement.
                </p>
              </div>
            )}
            <div className="pagination">
              <span>{q.data?.total ?? 0} campaigns</span>
              <button
                className="btn secondary"
                disabled={page === 1}
                onClick={() => setPage((p) => p - 1)}
              >
                Previous
              </button>
              <span>{page}</span>
              <button
                className="btn secondary"
                disabled={page * 20 >= (q.data?.total ?? 0)}
                onClick={() => setPage((p) => p + 1)}
              >
                Next
              </button>
            </div>
          </>
        )}
      </div>
    </div>
  );
}
export default function Page() {
  return (
    <Guard permission="notifications.view">
      <Notifications />
    </Guard>
  );
}
