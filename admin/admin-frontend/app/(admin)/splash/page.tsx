"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api, type Admin } from "../../../lib/api";
import { ErrorMessage, Guard } from "../../../components/shell";

type Video = { id: string; url: string; bytes: number; createdAt: string };
type Splash = { current: Video | null; videos: Video[]; storageReady: boolean };

export default function Page() {
  return (
    <Guard permission="app-content.view">
      <SplashEditor />
    </Guard>
  );
}

function SplashEditor() {
  const client = useQueryClient();
  const [selected, setSelected] = useState<Video | null>(null);
  const [previewReady, setPreviewReady] = useState(false);
  const [message, setMessage] = useState("");
  const [fileError, setFileError] = useState("");
  const me = useQuery({
    queryKey: ["me"],
    queryFn: () => api<Admin>("/auth/me"),
  });
  const config = useQuery({
    queryKey: ["splash"],
    queryFn: () => api<Splash>("/admin/splash"),
  });
  const canManage = !!me.data?.permissions.includes("app-content.manage");
  const upload = useMutation({
    mutationFn: async (file: File) => {
      const body = new FormData();
      body.append("video", file);
      return api<Video>("/admin/splash/upload", {
        method: "POST",
        body,
        signal: AbortSignal.timeout(120000),
      });
    },
    onSuccess: (video) => {
      setSelected(video);
      setPreviewReady(false);
      setMessage("Video uploaded. Preview it, then publish when ready.");
      client.invalidateQueries({ queryKey: ["splash"] });
    },
  });
  const publish = useMutation({
    mutationFn: (videoId: string | null) =>
      api("/admin/splash", {
        method: "PUT",
        body: JSON.stringify({ videoId }),
      }),
    onSuccess: (_, videoId) => {
      setSelected(null);
      setPreviewReady(false);
      setMessage(
        videoId
          ? "Published. Riders will see this video the next time they open the connected app."
          : "Restored the video bundled with the app.",
      );
      client.invalidateQueries({ queryKey: ["splash"] });
    },
  });
  const busy = upload.isPending || publish.isPending;
  return (
    <div className="stack">
      <div>
        <h1>Splash video</h1>
        <p className="muted">
          Manage the video shown when the Rider app opens.
        </p>
      </div>
      <ErrorMessage error={config.error} />
      {config.error && (
        <button className="btn" onClick={() => config.refetch()}>
          Try again
        </button>
      )}
      {config.isPending ? (
        <div className="skeleton" />
      ) : (
        config.data && (
          <div className="two-col">
            <section className="card stack">
              <h2>Currently published</h2>
              {config.data.current ? (
                <>
                  <video
                    key={config.data.current.id}
                    src={config.data.current.url}
                    controls
                    playsInline
                    preload="metadata"
                    style={{
                      width: "100%",
                      maxHeight: 440,
                      background: "#042b46",
                      borderRadius: 0,
                    }}
                  />
                  <p className="muted">
                    Custom video �{" "}
                    {(config.data.current.bytes / 1048576).toFixed(1)} MB
                  </p>
                  {canManage && (
                    <button
                      className="btn secondary"
                      disabled={busy}
                      onClick={() => {
                        setMessage("");
                        publish.mutate(null);
                      }}
                    >
                      Restore bundled video
                    </button>
                  )}
                </>
              ) : (
                <p>The app is using its original bundled splash video.</p>
              )}
              <p className="muted">
                If the connection or video fails, the app falls back to its
                bundled video. Riders can always skip.
              </p>
            </section>
            {canManage && (
              <section className="card stack">
                <h2>Upload and preview</h2>
                <p className="muted">
                  Use a portrait MP4 (H.264), up to 20 MB. Keep it under 20
                  seconds for a quick start.
                </p>
                {!config.data.storageReady && (
                  <p className="error">
                    Video storage is not configured. Configure the backend
                    AWS S3 media bucket to enable uploads.
                  </p>
                )}
                <label>
                  Choose a video
                  <input
                    type="file"
                    accept="video/mp4,.mp4"
                    disabled={busy || !config.data.storageReady}
                    onChange={(event) => {
                      const file = event.currentTarget.files?.[0];
                      event.currentTarget.value = "";
                      if (!file) return;
                      setMessage("");
                      setFileError("");
                      upload.reset();
                      publish.reset();
                      if (
                        !file.name.toLowerCase().endsWith(".mp4") ||
                        file.size > 20 * 1024 * 1024 ||
                        file.size === 0
                      ) {
                        setFileError("Choose an MP4 video under 20 MB.");
                        return;
                      }
                      upload.mutate(file);
                    }}
                  />
                </label>
                {upload.isPending && <p role="status">Uploading video�</p>}
                {config.data.videos.length > 0 && (
                  <label>
                    Or choose an uploaded video
                    <select
                      value={selected?.id ?? ""}
                      disabled={busy}
                      onChange={(event) => {
                        setSelected(
                          config.data!.videos.find(
                            (video) => video.id === event.target.value,
                          ) ?? null,
                        );
                        setPreviewReady(false);
                        setFileError("");
                        setMessage("");
                      }}
                    >
                      <option value="">Select a video</option>
                      {config.data.videos.map((video) => (
                        <option key={video.id} value={video.id}>
                          {new Date(video.createdAt).toLocaleString()} �{" "}
                          {(video.bytes / 1048576).toFixed(1)} MB
                        </option>
                      ))}
                    </select>
                  </label>
                )}
                {selected && (
                  <>
                    <video
                      key={selected.id}
                      src={selected.url}
                      controls
                      playsInline
                      preload="auto"
                      onCanPlay={() => setPreviewReady(true)}
                      onError={() => {
                        setPreviewReady(false);
                        setFileError(
                          "This video cannot be played. Upload an MP4 encoded with H.264.",
                        );
                      }}
                      style={{
                        width: "100%",
                        maxHeight: 440,
                        background: "#042b46",
                        borderRadius: 0,
                      }}
                    />
                    <button
                      className="btn"
                      disabled={
                        busy ||
                        !previewReady ||
                        config.data.current?.id === selected.id
                      }
                      onClick={() => {
                        setMessage("");
                        publish.mutate(selected.id);
                      }}
                    >
                      {publish.isPending ? "Publishing�" : "Publish this video"}
                    </button>
                  </>
                )}
              </section>
            )}
          </div>
        )
      )}
      {fileError && (
        <p role="alert" className="error">
          {fileError}
        </p>
      )}
      <ErrorMessage error={upload.error ?? publish.error} />
      {message && <p role="status">{message}</p>}
    </div>
  );
}
