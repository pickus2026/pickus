"use client";
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { api } from "../../../lib/api";
import { Guard, ErrorMessage } from "../../../components/shell";
type Log = {
  id: string;
  actorId: string | null;
  action: string;
  resourceId: string | null;
  createdAt: string;
  details: unknown;
};
const date = (value: string) =>
  new Date(value).toLocaleString("en-IN", {
    timeZone: "Asia/Kolkata",
    dateStyle: "medium",
    timeStyle: "short",
  });
function Audit() {
  const [page, setPage] = useState(1);
  const q = useQuery({
    queryKey: ["audit", page],
    queryFn: () => api<{ rows: Log[]; total: number }>(`/audit?page=${page}`),
  });
  return (
    <div className="stack">
      <div>
        <h1>Audit log</h1>
        <p className="muted">
          Security and access changes. Times shown in Asia/Kolkata.
        </p>
      </div>
      <ErrorMessage error={q.error} />
      <div className="card">
        {q.isPending ? (
          <div className="skeleton" />
        ) : (
          <>
            <div className="table-wrap">
              <table className="responsive-table">
                <thead>
                  <tr>
                    <th>Action</th>
                    <th>Actor</th>
                    <th>Resource</th>
                    <th>Time</th>
                    <th>Details</th>
                  </tr>
                </thead>
                <tbody>
                  {q.data?.rows.map((r) => (
                    <tr key={r.id}>
                      <td data-label="Action">
                        <strong>{r.action}</strong>
                      </td>
                      <td data-label="Actor">{r.actorId ?? "System"}</td>
                      <td data-label="Resource">{r.resourceId ?? "—"}</td>
                      <td data-label="Time" style={{ whiteSpace: "nowrap" }}>
                        {date(r.createdAt)}
                      </td>
                      <td data-label="Details">
                        <details>
                          <summary>View</summary>
                          <pre style={{ whiteSpace: "pre-wrap" }}>
                            {JSON.stringify(r.details, null, 2)}
                          </pre>
                        </details>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            {!q.data?.rows.length && (
              <p className="muted">No audit events recorded.</p>
            )}
            <div className="pagination">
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
                disabled={page * 30 >= (q.data?.total ?? 0)}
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
    <Guard permission="audit.view">
      <Audit />
    </Guard>
  );
}
