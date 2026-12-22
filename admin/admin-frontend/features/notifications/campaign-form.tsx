"use client";
import { useState } from "react";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { useRouter } from "next/navigation";
import { useForm } from "react-hook-form";
import { Bell, ImagePlus, X } from "lucide-react";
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
const categories = [
  "GENERAL",
  "INCENTIVES",
  "EARNINGS",
  "PAYMENT",
  "KYC",
  "DOCUMENT_EXPIRY",
  "TRAINING",
  "SAFETY",
  "APP_UPDATE",
  "MAINTENANCE",
  "SERVICE_ZONE",
  "PROMOTIONAL",
  "OPERATIONAL",
];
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
  name: string;
  title: string;
  description: string;
  application: string;
  category: string;
  city: string;
  zone: string;
  availability: string;
  kycStatus: string;
  destination: string;
  externalUrl: string;
  expiry: string;
  priority: string;
};
const label = (s: string) => s.toLowerCase().replaceAll("_", " ");
function istInput(value: string) {
  return new Date(new Date(value).getTime() + 330 * 60000)
    .toISOString()
    .slice(0, 16);
}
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
    [platform, setPlatform] = useState("Android"),
    [expanded, setExpanded] = useState(true),
    [showLibrary, setShowLibrary] = useState(false);
  const me = useQuery<Admin>({ queryKey: ["me"] });
  const {
    register,
    watch,
    handleSubmit,
    formState: { errors },
  } = useForm<Fields>({
    defaultValues: {
      name: campaign?.name ?? "",
      title: campaign?.title ?? "",
      description: campaign?.description ?? "",
      category: campaign?.category ?? "GENERAL",
      application: campaign?.application ?? "CAPTAIN",
      city: campaign?.audience.city ?? "",
      zone: campaign?.audience.zone ?? "",
      availability: campaign?.audience.availability ?? "",
      kycStatus: campaign?.audience.kycStatus ?? "",
      destination: campaign?.destination ?? "HOME",
      externalUrl: campaign?.externalUrl ?? "",
      priority: campaign?.priority ?? "NORMAL",
      expiry: istInput(
        campaign?.expiresAt ??
          new Date(Date.now() + 7 * 86400_000).toISOString(),
      ),
    },
  });
  const values = watch();
  const audience = {
    ...(values.city ? { city: values.city } : {}),
    ...(values.zone ? { zone: values.zone } : {}),
    ...(values.availability ? { availability: values.availability } : {}),
    ...(values.kycStatus ? { kycStatus: values.kycStatus } : {}),
  };
  const preview = useQuery({
    queryKey: ["audience", values.application, audience],
    queryFn: () =>
      api<{ recipients: number; devices: number }>(
        "/admin/notifications/preview-audience",
        {
          method: "POST",
          body: JSON.stringify({ application: values.application, audience }),
        },
      ),
    enabled: me.data?.permissions.includes("notifications.create"),
  });
  const library = useQuery({
    queryKey: ["media"],
    queryFn: () => api<Media[]>("/admin/media"),
    enabled: showLibrary,
  });
  const save = useMutation({
    mutationFn: (body: unknown) =>
      api<{ id: string }>(
        campaign
          ? `/admin/notifications/${campaign.id}`
          : "/admin/notifications",
        { method: campaign ? "PATCH" : "POST", body: JSON.stringify(body) },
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
      className="two-col"
      onSubmit={handleSubmit((v) => {
        const expiry = new Date(`${v.expiry}:00+05:30`);
        if (!Number.isFinite(expiry.getTime())) return;
        save.mutate({
          name: v.name,
          title: v.title,
          description: v.description,
          category: v.category,
          application: v.application,
          audience,
          destination: v.destination,
          externalUrl: v.destination === "EXTERNAL" ? v.externalUrl : null,
          priority: v.priority,
          mediaId: media?.id ?? null,
          expiresAt: expiry.toISOString(),
        });
      })}
    >
      <div className="stack">
        <section className="card stack">
          <h2>Campaign content</h2>
          <button
            type="button"
            className="btn secondary"
            onClick={() => {
              const section = document.getElementById("notification-image");
              section?.scrollIntoView({ behavior: "smooth", block: "start" });
              section?.focus({ preventScroll: true });
            }}
          >
            <ImagePlus size={20} />
            {media ? "Change notification image" : "Add notification image"}
          </button>
          <label>
            Internal campaign name
            <input
              {...register("name", {
                required: true,
                minLength: 2,
                maxLength: 100,
              })}
            />
          </label>
          <label>
            Notification title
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
                border: "1px solid #cbd9e0",
                borderRadius: 8,
                fontFamily: "inherit",
              }}
            />
          </label>
          <div className="two-col">
            <label>
              Category
              <select {...register("category")}>
                {categories.map((c) => (
                  <option key={c} value={c}>
                    {label(c)}
                  </option>
                ))}
              </select>
            </label>
            <label>
              Priority
              <select {...register("priority")}>
                <option>NORMAL</option>
                <option>HIGH</option>
              </select>
            </label>
          </div>
          <div className="notice">
            Use general announcements only. Do not include prescriptions,
            addresses or identity information in lock-screen content.
          </div>
        </section>
        <section className="card stack" id="notification-image" tabIndex={-1}>
          <h2>Notification image</h2>
          {media ? (
            <div className="stack">
              <img
                src={media.url}
                alt="Campaign artwork"
                style={{
                  width: "100%",
                  aspectRatio: 2,
                  objectFit: "cover",
                  borderRadius: 10,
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
          <h2>Audience & destination</h2>
          <label>
            Target application
            <select {...register("application")}>
              <option value="CAPTAIN">Rider app</option>
              <option value="MEDICAL">Medical shop app</option>
            </select>
          </label>
          <div className="two-col">
            <label>
              City
              <input placeholder="All cities" {...register("city")} />
            </label>
            <label>
              Zone
              <input placeholder="All zones" {...register("zone")} />
            </label>
            <label>
              Availability
              <select {...register("availability")}>
                <option value="">All statuses</option>
                {["ONLINE", "OFFLINE", "BUSY"].map((s) => (
                  <option key={s}>{s}</option>
                ))}
              </select>
            </label>
            <label>
              KYC status
              <select {...register("kycStatus")}>
                <option value="">All KYC statuses</option>
                {[
                  "NOT_SUBMITTED",
                  "PENDING",
                  "UNDER_REVIEW",
                  "RESUBMISSION_REQUIRED",
                  "APPROVED",
                  "REJECTED",
                  "EXPIRED",
                ].map((s) => (
                  <option key={s}>{s}</option>
                ))}
              </select>
            </label>
          </div>
          <label>
            Open app screen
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
          <label>
            Expiry (Asia/Kolkata)
            <input
              type="datetime-local"
              {...register("expiry", { required: true })}
            />
          </label>
        </section>
        <ErrorMessage error={save.error} />
        {Object.keys(errors).length > 0 && (
          <p className="error">Complete all required fields.</p>
        )}
        <button
          className="btn"
          disabled={save.isPending || uploadProgress !== null}
        >
          {save.isPending ? "Saving…" : "Save draft"}
        </button>
      </div>
      <aside
        className="stack"
        style={{ alignContent: "start", position: "sticky", top: 100 }}
      >
        <section className="card stack">
          <h2>Live notification preview</h2>
          <div className="row">
            {["Android", "iOS", "In-app"].map((p) => (
              <button
                type="button"
                key={p}
                className={`btn ${platform === p ? "" : "secondary"}`}
                onClick={() => setPlatform(p)}
              >
                {p}
              </button>
            ))}
          </div>
          <div
            style={{
              background: "#eef3f7",
              padding: 18,
              borderRadius: 24,
              border: "6px solid #243746",
              minHeight: 290,
            }}
          >
            <p style={{ textAlign: "center", fontSize: 11, color: "#516777" }}>
              9:41 · {platform}
            </p>
            <article className="card" style={{ padding: 15 }}>
              <div
                className="row"
                style={{ color: "#024386", fontSize: 12, marginBottom: 12 }}
              >
                <Bell size={15} />
                Pickus · now
              </div>
              <strong style={{ overflowWrap: "anywhere" }}>
                {values.title || "Your notification title"}
              </strong>
              <p
                style={{ fontSize: 13, marginTop: 6, overflowWrap: "anywhere" }}
              >
                {values.description || "Your announcement will appear here."}
              </p>
              {expanded && media && (
                <img
                  src={media.url}
                  alt="Expanded notification"
                  style={{
                    width: "100%",
                    aspectRatio: 2,
                    objectFit: "cover",
                    borderRadius: 8,
                  }}
                />
              )}
              <small className="muted">
                Opens: {label(values.destination)}
              </small>
            </article>
          </div>
          <label className="permission">
            <input
              type="checkbox"
              checked={expanded}
              onChange={(e) => setExpanded(e.target.checked)}
            />
            Expanded preview
          </label>
          <p className="muted" style={{ fontSize: 12 }}>
            Illustrative preview. Device appearance varies. iOS images require a
            Notification Service Extension.
          </p>
        </section>
        <section className="card stack">
          <h2>Audience estimate</h2>
          <ErrorMessage error={preview.error} />
          <strong style={{ fontSize: 32 }}>
            {preview.isPending
              ? "…"
              : (preview.data?.recipients ?? "Unavailable")}
          </strong>
          <span className="muted">
            eligible accounts · {preview.data?.devices ?? 0} active devices
          </span>
          <div className="notice">
            Only connected accounts that opted in are included.
          </div>
        </section>
      </aside>
    </form>
  );
}
