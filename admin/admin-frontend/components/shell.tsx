"use client";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { usePathname, useRouter } from "next/navigation";
import Link from "next/link";
import { BrandLogo } from "./brand-logo";
import { useEffect, useState } from "react";
import {
  Activity,
  LayoutDashboard,
  LogOut,
  Menu,
  ShieldCheck,
  Users,
  X,
  Settings,
  Bell,
  Package,
  Headphones,
  FileText,
  ChevronDown,
  PanelLeftClose,
  PanelLeftOpen,
} from "lucide-react";
import { api, ApiError, type Admin } from "../lib/api";
export function Shell({ children }: { children: React.ReactNode }) {
  const router = useRouter(),
    path = usePathname(),
    client = useQueryClient(),
    [open, setOpen] = useState(false),
    [collapsed, setCollapsed] = useState(false),
    [activeNavSection, setActiveNavSection] = useState<"app" | null>("app"),
    [error, setError] = useState("");
  const me = useQuery({
    queryKey: ["me"],
    queryFn: () => api<Admin>("/auth/me"),
  });
  useEffect(() => {
    const expired = () => {
      client.clear();
      router.replace("/login?expired=1");
    };
    window.addEventListener("pickus-session-expired", expired);
    return () => window.removeEventListener("pickus-session-expired", expired);
  }, [client, router]);
  useEffect(() => {
    if (me.error instanceof ApiError && me.error.status === 401) {
      client.clear();
      router.replace("/login?expired=1");
    }
  }, [me.error, router, client]);
  useEffect(() => {
    setOpen(false);
    setActiveNavSection("app");
  }, [path]);
  useEffect(() => {
    if (!open) return;
    const prevOverflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape") setOpen(false);
    };
    window.addEventListener("keydown", onKeyDown);
    return () => {
      document.body.style.overflow = prevOverflow;
      window.removeEventListener("keydown", onKeyDown);
    };
  }, [open]);
  const logout = async () => {
    try {
      await api("/auth/logout", { method: "POST", body: "{}" });
      client.clear();
      router.replace("/login");
    } catch (e) {
      setError((e as Error).message);
    }
  };
  if (me.isPending)
    return (
      <main className="content stack" aria-label="Loading account">
        <div className="skeleton" />
        <div className="skeleton" />
      </main>
    );
  if (!me.data)
    return (
      <div className="page-error card stack">
        <h1>Unable to load your account</h1>
        <p className="error">{me.error?.message}</p>
        <button className="btn" onClick={() => me.refetch()}>
          Try again
        </button>
      </div>
    );
  const allowed = (p: string) => !p || me.data!.permissions.includes(p);
  const liveLinks = [
    { href: "/captains", label: "Riders", icon: Users, permission: "captains.view", group: "Operations" },
    { href: "/delivery", label: "Orders & deliveries", icon: Package, permission: "delivery.view", group: "Operations" },
    { href: "/captain-support", label: "Support tickets", icon: Headphones, permission: "support.view", group: "Operations" },
    { href: "/splash", label: "Splash video", icon: FileText, permission: "app-content.view", group: "Application" },
    { href: "/legal", label: "Privacy & disclaimer", icon: FileText, permission: "app-content.view", group: "Application" },
    {
      href: "/",
      label: "Dashboard",
      icon: LayoutDashboard,
      permission: "dashboard.view",
      group: "Overview",
    },
    {
      href: "/admins",
      label: "Admin management",
      icon: Users,
      permission: "admins.view",
      group: "Administration",
    },
    {
      href: "/roles",
      label: "Roles & permissions",
      icon: ShieldCheck,
      permission: "roles.view",
      group: "Administration",
    },
    {
      href: "/audit",
      label: "Security audit",
      icon: Activity,
      permission: "audit.view",
      group: "Administration",
    },
    {
      href: "/notifications",
      label: "Notifications",
      icon: Bell,
      permission: "notifications.view",
      group: "Communication",
    },
    {
      href: "/account",
      label: "My account",
      icon: Settings,
      permission: "",
      group: "Administration",
    },
  ].filter((l) => allowed(l.permission));
  const sections = [
    { key: "app" as const, label: "App & administration", links: liveLinks },
  ];
  const links = sections.flatMap((section) => section.links);
  const groupOrder = ["Overview", "Operations", "Application", "Communication", "Administration"];
  const current = links.find(
      (l) =>
        l.href === path || (l.href !== "/" && path.startsWith(`${l.href}/`)),
    );
  return (
    <div className={`shell ${collapsed ? "sidebar-collapsed" : ""}`}>
      <aside className={`sidebar ${open ? "open" : ""}`}>
        <div className="row between brand-row">
          <Link href="/" aria-label="Pickus home">
            <BrandLogo />
          </Link>
          <button
            aria-label="Close menu"
            className="icon-btn mobile-menu"
            onClick={() => setOpen(false)}
          >
            <X size={17} />
          </button>
        </div>
        <div className="workspace-label">
          <span className="availability-dot" />
          Operations workspace
        </div>
        <nav aria-label="Admin navigation">
          {sections.map((section) => (
            <section className="nav-section" key={section.key}>
              <button type="button" className="nav-section-toggle"
                aria-expanded={activeNavSection === section.key}
                aria-controls={`nav-section-${section.key}`}
                onClick={() => setActiveNavSection(activeNavSection === section.key ? null : section.key)}>
                <span>{section.label}</span><ChevronDown size={15} aria-hidden="true" />
              </button>
              <div id={`nav-section-${section.key}`} hidden={!collapsed && activeNavSection !== section.key}>
              {groupOrder.filter((group) => section.links.some((link) => link.group === group)).map((group) => (
                <div className="nav-group" key={group}>
                  <h3>{group}</h3>
                  {section.links.filter((link) => link.group === group).map((l) => (
                  <Link
                    aria-current={path === l.href || (l.href !== "/" && path.startsWith(`${l.href}/`)) ? "page" : undefined}
                    title={l.label}
                    className={
                      path === l.href ||
                      (l.href !== "/" && path.startsWith(`${l.href}/`))
                        ? "active"
                        : ""
                    }
                    key={l.href}
                    href={l.href}
                  >
                    <l.icon size={17} />
                    <span>{l.label}</span>
                  </Link>
                  ))}
                </div>
              ))}
              </div>
            </section>
          ))}
        </nav>
        <div className="sidebar-footer">
          <span className="data-source-tag">
            Real app data
          </span>
          <button
            className="icon-btn desktop-collapse"
            aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}
            onClick={() => setCollapsed((c) => !c)}
          >
            {collapsed ? (
              <PanelLeftOpen size={18} />
            ) : (
              <PanelLeftClose size={18} />
            )}
          </button>
        </div>
      </aside>
      {open && (
        <button
          className="mobile-overlay"
          aria-label="Dismiss menu"
          onClick={() => setOpen(false)}
        />
      )}
      <div className="main">
        <header className="topbar">
          <div className="row topbar-left">
            <button
              aria-label="Open menu"
              className="icon-btn mobile-menu"
              onClick={() => setOpen(true)}
            >
              <Menu size={19} />
            </button>
            <span className="breadcrumb">
              <span className="breadcrumb-root">Workspace <span>/</span>{" "}</span>
              <strong>{current?.label ?? "Administration"}</strong>
            </span>
          </div>
          <div className="topbar-controls">
            {allowed("notifications.view") && <Link className="icon-btn" href="/notifications" aria-label="Notifications"><Bell size={18} /></Link>}
            <details className="top-dropdown profile-dropdown">
              <summary className="row" aria-label="Account menu">
                <span className="avatar">{me.data.name.slice(0, 1)}</span>
                <span className="profile-name">
                  <strong>{me.data.name}</strong>
                  <small>
                    {me.data.superAdmin ? "Super Admin" : "Administrator"}
                  </small>
                </span>
                <ChevronDown size={14} />
              </summary>
              <div className="dropdown-panel">
                <Link href="/account">
                  <Settings size={16} />
                  My account
                </Link>
                {allowed("notifications.view") && (
                  <Link href="/notifications">
                    <Bell size={16} />
                    Notifications
                  </Link>
                )}
                <button onClick={logout}>
                  <LogOut size={16} />
                  Sign out
                </button>
              </div>
            </details>
            <button
              className="icon-btn standalone-logout"
              aria-label="Sign out"
              onClick={logout}
            >
              <LogOut size={17} />
            </button>
          </div>
        </header>
        <main className="content">
          {error && (
            <p className="error" role="alert">
              {error}
            </p>
          )}
          {children}
        </main>
      </div>
    </div>
  );
}
export function Guard({
  permission,
  children,
}: {
  permission: string;
  children: React.ReactNode;
}) {
  const { data } = useQuery<Admin>({ queryKey: ["me"] });
  return data?.permissions.includes(permission) ? (
    <>{children}</>
  ) : (
    <div className="card">
      <h1>Access denied</h1>
      <p className="muted">
        Your account does not have permission to view this module.
      </p>
    </div>
  );
}
export function ErrorMessage({ error }: { error: unknown }) {
  return error ? (
    <p className="error" role="alert">
      {error instanceof Error ? error.message : "Request failed"}
    </p>
  ) : null;
}
