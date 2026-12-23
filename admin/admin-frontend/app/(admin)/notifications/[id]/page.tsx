"use client";
import { use } from "react";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { api, type Admin } from "../../../../lib/api";
import { Guard, ErrorMessage } from "../../../../components/shell";
import {
  CampaignForm,
  type Campaign,
} from "../../../../features/notifications/campaign-form";
function Details({ id }: { id: string }) {
  const client = useQueryClient(),
    [schedule, setSchedule] = useState(""),
    [editing, setEditing] = useState(false);
  const me = useQuery<Admin>({ queryKey: ["me"] }),
    q = useQuery({
      queryKey: ["campaign", id],
      queryFn: () => api<Campaign>(`/admin/notifications/${id}`),
    });
  const analytics = useQuery({
    queryKey: ["campaign-analytics", id],
    queryFn: () =>
      api<{
        recipients: number;
        opens: number;
        clicks: number;
        submissions: { status: string; _count: number }[];
      }>(`/admin/notifications/${id}/analytics`),
    enabled: me.data?.permissions.includes("notifications.analytics"),
  });
  const action = useMutation({
    mutationFn: ({ name, body }: { name: string; body?: unknown }) =>
      api(`/admin/notifications/${id}/${name}`, {
        method: "POST",
        body: JSON.stringify(body ?? {}),
      }),
    onSuccess: () => {
      client.invalidateQueries({ queryKey: ["campaign", id] });
      client.invalidateQueries({ queryKey: ["campaigns"] });
      client.invalidateQueries({ queryKey: ["notification-summary"] });
    },
  });
  const estimate = useQuery({
    queryKey: ["campaign-audience", id, q.data?.audience],
    queryFn: () =>
      api<{ recipients: number; devices: number }>(
        "/admin/notifications/preview-audience",
        {
          method: "POST",
          body: JSON.stringify({
            application: q.data!.application,
            audience: q.data!.audience,
          }),
        },
      ),
    enabled: !!q.data,
  });
  const can = (p: string) =>
    me.data?.permissions.includes(`notifications.${p}`);
  if (q.isPending) return <div className="skeleton" />;
  if (!q.data) return <ErrorMessage error={q.error} />;
  const c = q.data;
  if (editing && c.status === "DRAFT")
    return (
      <div className="stack">
        <button className="btn secondary" onClick={() => setEditing(false)}>
          Back to notification
        </button>
        <CampaignForm campaign={c} onSaved={() => setEditing(false)} />
      </div>
    );
  return (
    <div className="stack">
      <div className="row between">
        <div>
          <h1>{c.title}</h1>
        </div>
        <span className="badge pending">{c.status.replaceAll("_", " ")}</span>
      </div>
      <ErrorMessage error={action.error} />
      <div className="two-col">
        <section className="card stack">
          <p>{c.description}</p>
          {c.media && (
            <img
              alt="Notification image"
              src={c.media.url}
              style={{
                width: "100%",
                aspectRatio: 2,
                objectFit: "cover",
                borderRadius: 0,
              }}
            />
          )}
          <div className="notice">
            Destination: {c.destination} · Expires{" "}
            {new Date(c.expiresAt).toLocaleString("en-IN", {
              timeZone: "Asia/Kolkata",
            })}{" "}
            IST
          </div>
          {c.scheduledAt && (
            <p>
              Scheduled{" "}
              {new Date(c.scheduledAt).toLocaleString("en-IN", {
                timeZone: "Asia/Kolkata",
              })}{" "}
              IST
            </p>
          )}
        </section>
        <section className="card stack">
          <h2>Notification actions</h2>
          {c.repeatDaily && <div className="notice">
            Repeats daily at the selected IST time until expiry.
            {c.nextRepeatAt && <p>Next repeat: {new Date(c.nextRepeatAt).toLocaleString("en-IN", { timeZone: "Asia/Kolkata" })} IST</p>}
            {can("cancel") && <button className="btn secondary" disabled={action.isPending} onClick={() => action.mutate({name: "stop-repeat"})}>Stop daily repeat</button>}
            <p>Stopping repeat prevents future runs. Already scheduled notifications keep their own cancel control.</p>
          </div>}
          <ErrorMessage error={estimate.error} />
          <p className="muted">
            Current eligible audience: {estimate.data?.recipients ?? "loading"}{" "}
            accounts, {estimate.data?.devices ?? "loading"} devices. This is
            resolved again when processing starts.
          </p>
          {c.status === "DRAFT" && (
            <>
              {can("edit") && (
                <button
                  className="btn secondary"
                  onClick={() => setEditing(true)}
                >
                  Edit draft
                </button>
              )}
            </>
          )}
          {["DRAFT", "PENDING_APPROVAL"].includes(c.status) && (
            <>
              {can("send") && can("bulk") && (
                <button
                  className="btn"
                  disabled={action.isPending || !estimate.data?.recipients}
                  onClick={() => {
                    if (
                      window.confirm(
                        `Send “${c.title}” to ${estimate.data?.recipients} eligible ${c.application} accounts now?`,
                      )
                    )
                      action.mutate({ name: "send" });
                  }}
                >
                  Send now
                </button>
              )}
              {can("schedule") && can("bulk") && (
                <>
                  <label>
                    Schedule (Asia/Kolkata)
                    <input
                      type="datetime-local"
                      value={schedule}
                      onChange={(e) => setSchedule(e.target.value)}
                    />
                  </label>
                  <button
                    className="btn secondary"
                    disabled={action.isPending || !schedule}
                    onClick={() => {
                      const date = new Date(`${schedule}:00+05:30`);
                      if (
                        Number.isFinite(date.getTime()) &&
                        window.confirm(
                          `Schedule “${c.title}” for ${schedule.replace("T", " ")} IST?`,
                        )
                      )
                        action.mutate({
                          name: "schedule",
                          body: { scheduledAt: date.toISOString() },
                        });
                    }}
                  >
                    Schedule notification
                  </button>
                </>
              )}
            </>
          )}
          {["DRAFT", "PENDING_APPROVAL", "SCHEDULED"].includes(c.status) &&
            can("cancel") && (
              <button
                className="btn danger"
                disabled={action.isPending}
                onClick={() => {
                  if (window.confirm("Cancel this notification?"))
                    action.mutate({ name: "cancel" });
                }}
              >
                Cancel notification
              </button>
            )}
          <p className="muted">
            Sending requires completed push setup and connected mobile accounts.
            Drafts can be prepared and reviewed while setup is pending.
          </p>
        </section>
      </div>
      {can("analytics") && (
        <section className="card stack">
          <h2>Notification analytics</h2>
          <ErrorMessage error={analytics.error} />
          {analytics.data && (
            <>
              <div className="row">
                <span>
                  Inbox recipients: <strong>{analytics.data.recipients}</strong>
                </span>
                <span>
                  Opened: <strong>{analytics.data.opens}</strong>
                </span>
                <span>
                  Clicked: <strong>{analytics.data.clicks}</strong>
                </span>
              </div>
              {analytics.data.submissions.map((s) => (
                <div className="row between" key={s.status}>
                  <span>{s.status}</span>
                  <strong>{s._count}</strong>
                </div>
              ))}
              <p className="muted">
                Provider acceptance is separate from delivery and reading.
                Confirmed device delivery is unavailable.
              </p>
            </>
          )}
        </section>
      )}
    </div>
  );
}
export default function Page({ params }: { params: Promise<{ id: string }> }) {
  const { id } = use(params);
  return (
    <Guard permission="notifications.view">
      <Details id={id} />
    </Guard>
  );
}
