"use client";
import { useState } from "react";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { useRouter } from "next/navigation";
import { useForm } from "react-hook-form";
import { ImagePlus, X } from "lucide-react";
import { API_BASE, api, type Admin } from "../../lib/api";
import { ErrorMessage } from "../../components/shell";
export type Media = {
  id: string;
  url: string;
  width: number;
  height: number;
  bytes: number;
};
export type Campaign = {
  repeatDaily: boolean;
  nextRepeatAt: string | null;
  id: string;
  name: string;
  title: string;
  description: string;
  category: string;
  application: string;
  audience: {
    city?: string;
    zone?: string;
    vehicle?: string;
    availability?: string;
    kycStatus?: string;
  };
  destination: string;
  externalUrl?: string | null;
  priority: string;
  mediaId?: string | null;
  media?: Media | null;
  expiresAt: string;
  status: string;
  createdBy: string;
  approvedBy: string | null;
  scheduledAt: string | null;
};
const destinations = [
  "HOME",
  "EARNINGS",
  "WALLET",
  "ORDER_HISTORY",
  "KYC",
  "DOCUMENT_RENEWAL",
  "PROFILE",
  "INCENTIVES",
  "SUPPORT",
  "APP_UPDATE",
  "NOTIFICATION",
  "EXTERNAL",
];
type Fields = {
  title: string;
  description: string;
  destination: string;
  externalUrl: string;
};
const label = (s: string) => s.toLowerCase().replaceAll("_", " ");
export function CampaignForm({
  campaign,
  onSaved,
}: {
  campaign?: Campaign;
  onSaved?: () => void;
}) {
  const router = useRouter(),
    client = useQueryClient(),
    [media, setMedia] = useState<Media | null>(campaign?.media ?? null),
    [uploadProgress, setUploadProgress] = useState<number | null>(null),
    [uploadError, setUploadError] = useState(""),
    [schedule, setSchedule] = useState(""),
    [repeatDaily, setRepeatDaily] = useState(false),
    [scheduleError, setScheduleError] = useState(""),
    [showLibrary, setShowLibrary] = useState(false);
  const me = useQuery<Admin>({ queryKey: ["me"] });
  const {
    register,
    watch,
    handleSubmit,
    formState: { errors },
  } = useForm<Fields>({
    defaultValues: {
      title: campaign?.title ?? "",
      description: campaign?.description ?? "",
      destination: campaign?.destination ?? "HOME",
      externalUrl: campaign?.externalUrl ?? "",
    },
  });
  const values = watch();
  const library = useQuery({
    queryKey: ["media"],
    queryFn: () => api<Media[]>("/admin/media"),
    enabled: showLibrary,
  });
  const save = useMutation({
    mutationFn: ({ body, scheduledAt, repeatDaily }: { body: unknown; scheduledAt?: string; repeatDaily?: boolean }) =>
      api<{ id: string }>(
        campaign
          ? `/admin/notifications/${campaign.id}`
          : `/admin/notifications/${scheduledAt ? "schedule-new" : "send-now"}`,
        { method: campaign ? "PATCH" : "POST", body: JSON.stringify(campaign ? body : {
          notification: body, repeatDaily: repeatDaily === true, ...(scheduledAt ? { scheduledAt } : {}),
        }) },
      ),
    onSuccess: (c) => {
      client.invalidateQueries({ queryKey: ["campaigns"] });
      client.invalidateQueries({ queryKey: ["campaign", campaign?.id] });
      onSaved?.();
      router.push(`/notifications/${campaign?.id ?? c.id}`);
    },
  });
  function upload(file: File) {
    if (
      !["image/jpeg", "image/png", "image/webp"].includes(file.type) ||
      file.size > 5 * 1024 * 1024
    ) {
      setUploadError("Choose a JPG, PNG or WebP image under 5 MB.");
      return;
    }
    const xhr = new XMLHttpRequest(),
      data = new FormData();
    data.append("image", file);
    xhr.open("POST", `${API_BASE}/api/admin/notifications/upload-image`);
    xhr.withCredentials = true;
    xhr.timeout = 30000;
    setUploadError("");
    setUploadProgress(0);
    xhr.upload.onprogress = (e) => {
      if (e.lengthComputable)
        setUploadProgress(Math.round((e.loaded / e.total) * 100));
    };
    xhr.onload = () => {
      setUploadProgress(null);
      try {
        const body = JSON.parse(xhr.responseText);
        if (xhr.status >= 200 && xhr.status < 300) {
          setMedia(body);
          client.invalidateQueries({ queryKey: ["media"] });
        } else setUploadError(body.error ?? "Upload failed");
      } catch {
        setUploadError("Unexpected upload response");
      }
    };
    xhr.onerror = xhr.ontimeout = () => {
      setUploadProgress(null);
      setUploadError("Upload failed. Check your connection and try again.");
    };
    xhr.send(data);
  }
  return (
    <form
      className="stack"
      onSubmit={handleSubmit((v, event) => {
        const scheduleRequested = !campaign && (event?.nativeEvent as SubmitEvent).submitter?.getAttribute("value") === "schedule";
        const scheduledAt = scheduleRequested ? new Date(`${schedule}:00+05:30`) : null;
        if (scheduleRequested && (!schedule || !Number.isFinite(scheduledAt!.getTime()) || scheduledAt! <= new Date())) {
          setScheduleError("Choose a future date and time.");
          return;
        }
        setScheduleError("");
        const savedExpiry = campaign && new Date(campaign.expiresAt).getTime() > Date.now() && new Date(campaign.expiresAt).getTime() < Date.now() + 30 * 86400_000
          ? campaign.expiresAt
          : null;
        const expiry = scheduledAt
          ? new Date(scheduledAt.getTime() + 7 * 86400_000)
          : new Date(Date.now() + 7 * 86400_000);
        if (expiry.getTime() > Date.now() + 30 * 86400_000) {
          setScheduleError("Schedule within the next 23 days.");
          return;
        }
        save.mutate({ body: {
          name: campaign?.name ?? `${v.title.trim()} notification`,
          title: v.title,
          description: v.description,
          category: campaign?.category ?? "GENERAL",
          application: campaign?.application ?? "CAPTAIN",
          audience: campaign?.audience ?? {},
          destination: v.destination,
          externalUrl: v.destination === "EXTERNAL" ? v.externalUrl : null,
          priority: campaign?.priority ?? "NORMAL",
          mediaId: media?.id ?? null,
          expiresAt: savedExpiry ?? expiry.toISOString(),
        }, repeatDaily, ...(scheduledAt ? { scheduledAt: scheduledAt.toISOString() } : {}) });
      })}
    >
      <div className="stack">
        <section className="card stack">
          <h2>Notification</h2>
          <label>
            Title
            <input
              maxLength={100}
              {...register("title", { required: true, maxLength: 100 })}
            />
          </label>
          <label>
            Description
            <textarea
              rows={4}
              maxLength={1000}
              {...register("description", { required: true, maxLength: 1000 })}
              style={{
                padding: 12,
                border: "1px solid #bfc9d4",
                borderRadius: 0,
                fontFamily: "inherit",
              }}
            />
          </label>
        </section>
        <section className="card stack">
          <h2>Image</h2>
          {media ? (
            <div className="stack">
              <img
                src={media.url}
                alt="Campaign artwork"
                style={{
                  width: "100%",
                  aspectRatio: 2,
                  objectFit: "cover",
                  borderRadius: 0,
                }}
              />
              <button
                type="button"
                className="btn secondary"
                onClick={() => setMedia(null)}
              >
                <X size={16} />
                Remove image
              </button>
            </div>
          ) : (
            <p className="muted">
              Optional. Images are optimized to 1200 × 600 pixels.
            </p>
          )}
          {me.data?.permissions.includes("notifications.upload") && (
            <label
              onDragOver={(e) => e.preventDefault()}
              onDrop={(e) => {
                e.preventDefault();
                const f = e.dataTransfer.files[0];
                if (f && uploadProgress === null) upload(f);
              }}
              className="permission"
              style={{ border: "1px dashed #02A8C3", padding: 20 }}
            >
              <ImagePlus size={20} />
              <span>
                Drop an image or choose a file
                <input
                  disabled={uploadProgress !== null}
                  type="file"
                  accept="image/jpeg,image/png,image/webp"
                  onChange={(e) => {
                    const file = e.target.files?.[0];
                    if (file) upload(file);
                    e.target.value = "";
                  }}
                />
              </span>
            </label>
          )}
          {uploadProgress !== null && (
            <label>
              Uploading {uploadProgress}%
              <progress
                max={100}
                value={uploadProgress}
                style={{ width: "100%" }}
              />
            </label>
          )}
          {uploadError && (
            <p className="error" role="alert">
              {uploadError}
            </p>
          )}
          <button
            type="button"
            className="btn secondary"
            onClick={() => setShowLibrary((v) => !v)}
          >
            {showLibrary ? "Close media library" : "Choose from media library"}
          </button>
          {showLibrary && (
            <>
              <ErrorMessage error={library.error} />
              {library.isPending ? (
                <div className="skeleton" />
              ) : library.data?.length ? (
                <div className="permission-grid">
                  {library.data.map((m) => (
                    <button
                      type="button"
                      key={m.id}
                      aria-label="Select campaign image"
                      onClick={() => {
                        setMedia(m);
                        setShowLibrary(false);
                      }}
                    >
                      <img
                        alt="Media library artwork"
                        src={m.url}
                        style={{
                          width: "100%",
                          aspectRatio: 2,
                          objectFit: "cover",
                        }}
                      />
                    </button>
                  ))}
                </div>
              ) : (
                <p className="muted">No images uploaded yet.</p>
              )}
            </>
          )}
        </section>
        <section className="card stack">
          <h2>Navigation path</h2>
          <label>
            Open when tapped
            <select {...register("destination")}>
              {destinations.map((d) => (
                <option key={d} value={d}>
                  {label(d)}
                </option>
              ))}
            </select>
          </label>
          {values.destination === "EXTERNAL" && (
            <label>
              Approved HTTPS URL
              <input
                type="url"
                {...register("externalUrl", { required: true })}
              />
            </label>
          )}
        </section>
        {!campaign && <label>
          Schedule for later (optional, Asia/Kolkata)
          <input type="datetime-local" value={schedule} onChange={e => setSchedule(e.target.value)} />
        </label>}
        {!campaign && <label className="permission">
          <input type="checkbox" checked={repeatDaily} onChange={e => setRepeatDaily(e.target.checked)} />
          Repeat daily for 7 days
        </label>}
        {scheduleError && <p className="error" role="alert">{scheduleError}</p>}
        <ErrorMessage error={save.error} />
        {Object.keys(errors).length > 0 && (
          <p className="error">Complete all required fields.</p>
        )}
        <button
          className="btn"
          type="submit"
          value="send"
          disabled={save.isPending || uploadProgress !== null}
        >
          {save.isPending ? "Working…" : campaign ? "Save draft" : "Send now"}
        </button>
        {!campaign && <button className="btn secondary" type="submit" value="schedule" disabled={save.isPending || uploadProgress !== null || !schedule}>Schedule notification</button>}
      </div>
    </form>
  );
}
