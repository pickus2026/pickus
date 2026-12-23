"use client";
import Link from "next/link";
import { FilterToolbar } from "../../../components/filter-toolbar";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { useEffect, useRef, useState } from "react";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import {
  useReactTable,
  getCoreRowModel,
  flexRender,
  type ColumnDef,
} from "@tanstack/react-table";
import { Plus, X } from "lucide-react";
import { api, type Admin, type Role } from "../../../lib/api";
import { Guard, ErrorMessage } from "../../../components/shell";
const input = z.object({
  name: z.string().min(2),
  email: z.email(),
  password: z.string().min(12).max(72),
  roleIds: z.array(z.string()),
});
type FormInput = z.infer<typeof input>;
function Admins() {
  const client = useQueryClient(),
    [search, setSearch] = useState(""),
    [page, setPage] = useState(1),
    [edit, setEdit] = useState<Admin | null>(null);
  const dialog = useRef<HTMLDialogElement>(null),
    editDialog = useRef<HTMLDialogElement>(null);
  const me = useQuery<Admin>({ queryKey: ["me"] });
  const query = useQuery({
    queryKey: ["admins", search, page],
    queryFn: () =>
      api<{ rows: Admin[]; total: number }>(
        `/admins?search=${encodeURIComponent(search)}&page=${page}`,
      ),
  });
  const roles = useQuery({
    queryKey: ["roles"],
    queryFn: () => api<Role[]>("/roles"),
    enabled: !!me.data?.superAdmin,
  });
  const form = useForm<FormInput>({
    resolver: zodResolver(input),
    defaultValues: { roleIds: [] },
  });
  const create = useMutation({
    mutationFn: (body: FormInput) =>
      api("/admins", { method: "POST", body: JSON.stringify(body) }),
    onSuccess: () => {
      client.invalidateQueries({ queryKey: ["admins"] });
      dialog.current?.close();
      form.reset();
    },
  });
  const update = useMutation({
    mutationFn: (body: {
      active: boolean;
      roleIds: string[];
      currentPassword: string;
    }) =>
      api(`/admins/${edit!.id}`, {
        method: "PATCH",
        body: JSON.stringify(body),
      }),
    onSuccess: () => {
      client.invalidateQueries({ queryKey: ["admins"] });
      editDialog.current?.close();
    },
  });
  useEffect(() => {
    if (edit) editDialog.current?.showModal();
  }, [edit]);
  const columns: ColumnDef<Admin>[] = [
    {
      accessorKey: "name",
      header: "Administrator",
      cell: (ctx) => (
        <div>
          <strong>{ctx.row.original.name}</strong>
          <div className="muted">{ctx.row.original.email}</div>
        </div>
      ),
    },
    {
      id: "roles",
      header: "Access",
      cell: (ctx) =>
        ctx.row.original.superAdmin
          ? "Super Admin"
          : ctx.row.original.roles.map((r) => r.name).join(", ") ||
            "No role assigned",
    },
    {
      accessorKey: "active",
      header: "Status",
      cell: (ctx) => (
        <span className={`badge ${ctx.getValue() ? "" : "pending"}`}>
          {ctx.getValue() ? "Active" : "Inactive"}
        </span>
      ),
    },
    {
      id: "actions",
      header: "Actions",
      cell: (ctx) =>
        me.data?.superAdmin ? (
          <button
            className="btn secondary"
            onClick={() => {
              update.reset();
              void roles.refetch();
              setEdit(ctx.row.original);
            }}
          >
            Manage
          </button>
        ) : (
          <span className="muted">Read only</span>
        ),
    },
  ];
  const table = useReactTable({
    data: query.data?.rows ?? [],
    columns,
    getCoreRowModel: getCoreRowModel(),
  });
  return (
    <div className="stack">
      <div className="row between">
        <div>
          <h1>Admin management</h1>
          <p className="muted">Manage your team’s access to Pickus.</p>
        </div>
        {me.data?.superAdmin && (
          <button
            className="btn"
            onClick={() => {
              create.reset();
              dialog.current?.showModal();
            }}
          >
            <Plus size={16} />
            Add admin
          </button>
        )}
      </div>
      <div className="card">
        {me.data?.superAdmin && roles.data?.length === 0 && (
          <div className="notice admin-access-help">
            <strong>Create an access role first</strong>
            <p>Admins need a role to use Pickus. Choose the permissions on the Roles & permissions page, then return here and select that role under Manage.</p>
            <Link className="btn secondary" href="/roles">Create an access role</Link>
          </div>
        )}
        <FilterToolbar
          search={{
            label: "Search administrators",
            placeholder: "Search name or email",
            value: search,
            change: (value) => { setSearch(value); setPage(1); },
          }}
          onClear={() => { setSearch(""); setPage(1); }}
        />
        <ErrorMessage error={query.error} />
        {query.isPending ? (
          <div className="skeleton" />
        ) : (
          <>
            <div className="table-wrap">
              <table className="responsive-table">
                <thead>
                  {table.getHeaderGroups().map((g) => (
                    <tr key={g.id}>
                      {g.headers.map((h) => (
                        <th key={h.id}>
                          {flexRender(
                            h.column.columnDef.header,
                            h.getContext(),
                          )}
                        </th>
                      ))}
                    </tr>
                  ))}
                </thead>
                <tbody>
                  {table.getRowModel().rows.map((r) => (
                    <tr key={r.id}>
                      {r.getVisibleCells().map((c) => (
                        <td
                          key={c.id}
                          data-label={
                            typeof c.column.columnDef.header === "string"
                              ? c.column.columnDef.header
                              : undefined
                          }
                        >
                          {flexRender(c.column.columnDef.cell, c.getContext())}
                        </td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            {query.data?.rows.length === 0 && (
              <p className="muted">No administrators match your search.</p>
            )}
            <div className="pagination">
              <span>{query.data?.total ?? 0} administrators</span>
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
                disabled={page * 20 >= (query.data?.total ?? 0)}
                onClick={() => setPage((p) => p + 1)}
              >
                Next
              </button>
            </div>
          </>
        )}
      </div>
      <dialog ref={dialog}>
        <div className="row between">
          <h2>Add administrator</h2>
          <button
            aria-label="Close"
            className="btn secondary"
            onClick={() => dialog.current?.close()}
          >
            <X size={16} />
          </button>
        </div>
        <form
          className="stack"
          onSubmit={form.handleSubmit((v) => create.mutate(v))}
        >
          <label>
            Full name
            <input {...form.register("name")} />
          </label>
          <label>
            Email
            <input type="email" {...form.register("email")} />
          </label>
          <label>
            Temporary password
            <input
              type="password"
              autoComplete="new-password"
              {...form.register("password")}
            />
            <small className="muted">
              At least 12 characters. Share securely.
            </small>
          </label>
          <fieldset>
            <legend>Assigned roles</legend>
            <ErrorMessage error={roles.error} />
            {roles.isPending && <p className="muted">Loading available roles…</p>}
            {roles.data?.map((r) => (
              <label className="permission" key={r.id}>
                <input
                  type="checkbox"
                  value={r.id}
                  {...form.register("roleIds")}
                />
                <span><strong>{r.name}</strong><small className="muted role-summary">{r.permissions.length} permissions</small></span>
              </label>
            ))}
            {roles.data?.length === 0 && (
              <p>Create a role on <Link className="text-link" href="/roles">Roles & permissions</Link> before adding this admin.</p>
            )}
          </fieldset>
          {Object.entries(form.formState.errors).map(([k, v]) => (
            <p className="error" key={k}>
              {v.message}
            </p>
          ))}
          <ErrorMessage error={create.error} />
          <button
            className="btn"
            disabled={create.isPending || roles.isPending || !roles.data?.length}
          >
            Create administrator
          </button>
        </form>
      </dialog>
      <dialog ref={editDialog} onClose={() => setEdit(null)}>
        <div className="row between">
          <h2>Manage {edit?.name}</h2>
          <button
            aria-label="Close"
            className="btn secondary"
            onClick={() => editDialog.current?.close()}
          >
            <X size={16} />
          </button>
        </div>
        {edit && (
          <form
            key={edit.id}
            className="stack"
            onSubmit={(e) => {
              e.preventDefault();
              const data = new FormData(e.currentTarget);
              update.mutate({
                active: data.get("active") === "on",
                roleIds: data.getAll("roleIds").map(String),
                currentPassword: String(data.get("password")),
              });
            }}
          >
            <label className="permission">
              <input
                name="active"
                type="checkbox"
                defaultChecked={edit.active}
              />
              Account active
            </label>
            <fieldset>
              <legend>Access roles</legend>
              <ErrorMessage error={roles.error} />
              {roles.isPending && <p className="muted">Loading available roles…</p>}
              {roles.data?.map((r) => (
                <label className="permission" key={r.id}>
                  <input
                    name="roleIds"
                    value={r.id}
                    type="checkbox"
                    defaultChecked={edit.roles.some((a) => a.id === r.id)}
                  />
                  <span><strong>{r.name}</strong><small className="muted role-summary">{r.permissions.map((p) => p.replaceAll(".", " / ")).join(", ") || "No permissions in this role"}</small></span>
                </label>
              ))}
              {roles.data?.length === 0 && (
                <div className="admin-access-empty">
                  <p>No access roles exist yet. Create a role with the permissions this admin needs, then return to Manage.</p>
                  <Link className="btn secondary" href="/roles" onClick={() => editDialog.current?.close()}>Create an access role</Link>
                </div>
              )}
              {!!roles.data?.length && <p className="muted">Select one or more roles. The admin receives the permissions listed under each selected role.</p>}
            </fieldset>
            <div className="notice">
              Saving revokes this administrator’s active sessions. Super Admin
              access cannot be granted through this form.
            </div>
            <label>
              Your password
              <input
                name="password"
                type="password"
                autoComplete="current-password"
                required
              />
            </label>
            <ErrorMessage error={update.error} />
            <button className="btn" disabled={update.isPending || roles.isPending || !roles.data}>
              Save access changes
            </button>
          </form>
        )}
      </dialog>
    </div>
  );
}
export default function Page() {
  return (
    <Guard permission="admins.view">
      <Admins />
    </Guard>
  );
}
