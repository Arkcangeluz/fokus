"use client"

import { useEffect, useState } from "react"
import { useParams } from "next/navigation"
import { useTranslation } from "@/lib/i18n/language-provider"
import api from "@/lib/api-client"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Trash2, UserPlus, Shield, ShieldCheck, Eye } from "lucide-react"

type Member = {
  user_id: string
  email: string
  full_name?: string
  role: string
}

const roleIcons: Record<string, typeof Shield> = {
  owner: ShieldCheck,
  admin: ShieldCheck,
  member: Shield,
  viewer: Eye,
}

const roleColors: Record<string, string> = {
  owner: "text-amber-500 bg-amber-500/10",
  admin: "text-violet-500 bg-violet-500/10",
  member: "text-blue-500 bg-blue-500/10",
  viewer: "text-zinc-500 bg-zinc-500/10",
}

export default function MembersPage() {
  const { t } = useTranslation()
  const { id } = useParams()
  const [members, setMembers] = useState<Member[]>([])
  const [email, setEmail] = useState("")
  const [role, setRole] = useState("member")
  const [currentUserId, setCurrentUserId] = useState<string | null>(null)
  const [workspaceOwnerId, setWorkspaceOwnerId] = useState<string | null>(null)

  const load = () => api.get(`/api/v1/workspaces/${id}/members`).then((res) => setMembers(res.data)).catch(() => {})
  useEffect(() => {
    load()
    api.get(`/api/v1/workspaces/${id}`).then((res) => {
      setWorkspaceOwnerId(res.data.owner_id)
    }).catch(() => {})
    api.get("/api/v1/auth/me").then((res) => setCurrentUserId(res.data._id)).catch(() => {})
  }, [id])

  const isOwner = currentUserId && currentUserId === workspaceOwnerId

  const add = async (e: React.FormEvent) => {
    e.preventDefault()
    try {
      await api.post(`/api/v1/workspaces/${id}/members`, { email, role })
      setEmail("")
      load()
    } catch {}
  }

  const remove = async (uid: string) => {
    try {
      await api.delete(`/api/v1/workspaces/${id}/members/${uid}`)
      load()
    } catch {}
  }

  const changeRole = async (uid: string, newRole: string) => {
    try {
      await api.put(`/api/v1/workspaces/${id}/members/${uid}`, { role: newRole })
      load()
    } catch {}
  }

  return (
    <div className="animate-in">
      <div className="mb-6">
        <h1 className="text-2xl md:text-3xl font-bold">{t("members.title")}</h1>
        <p className="text-muted-foreground mt-1">{members.length} member{members.length !== 1 ? "s" : ""}</p>
      </div>

      {isOwner && (
        <Card className="mb-6 border-0 shadow-md">
          <CardHeader>
            <div className="flex items-center gap-2">
              <UserPlus className="h-4 w-4 text-primary" />
              <CardTitle className="text-base">{t("members.invite")}</CardTitle>
            </div>
          </CardHeader>
          <CardContent>
            <form onSubmit={add} className="flex flex-col sm:flex-row gap-3">
              <Input type="email" value={email} onChange={(e) => setEmail(e.target.value)} placeholder={t("members.email_placeholder")} required className="flex-1" />
              <select value={role} onChange={(e) => setRole(e.target.value)} className="flex h-10 rounded-xl border-2 border-input bg-background/50 px-3 text-sm focus:outline-none focus:ring-2 focus:ring-ring/20 focus:border-primary transition-all">
                <option value="member">{t("members.member")}</option>
                <option value="admin">{t("members.admin")}</option>
                <option value="viewer">{t("members.viewer")}</option>
              </select>
              <Button type="submit" className="w-full sm:w-auto">{t("members.invite_button")}</Button>
            </form>
          </CardContent>
        </Card>
      )}

      <Card className="border-0 shadow-md overflow-hidden">
        <div className="divide-y divide-border/50">
          {members.map((m) => {
            const RoleIcon = roleIcons[m.role] || Shield
            return (
              <div key={m.user_id} className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 px-5 py-4 hover:bg-accent/30 transition-colors">
                <div className="flex items-center gap-3 min-w-0">
                  <div className="flex items-center justify-center w-9 h-9 rounded-full bg-gradient-primary/10 text-primary font-semibold text-sm flex-shrink-0">
                    {(m.full_name || m.email).charAt(0).toUpperCase()}
                  </div>
                  <div className="min-w-0">
                    <p className="font-medium truncate">{m.full_name || m.email}</p>
                    <p className="text-sm text-muted-foreground truncate">{m.email}</p>
                  </div>
                </div>
                <div className="flex items-center gap-2 flex-shrink-0 self-end sm:self-auto">
                  <span className={`inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-[11px] font-medium ${roleColors[m.role] || roleColors.member}`}>
                    <RoleIcon className="h-3 w-3" />
                    {m.role === "owner" ? "Owner" : m.role === "admin" ? "Admin" : m.role === "viewer" ? "Viewer" : "Member"}
                  </span>
                  {m.role !== "owner" && (
                    <>
                      <select
                        value={m.role}
                        onChange={(e) => changeRole(m.user_id, e.target.value)}
                        className="h-8 rounded-lg border border-input bg-background px-2 text-xs focus:outline-none focus:ring-2 focus:ring-ring/20"
                      >
                        <option value="admin">{t("members.admin")}</option>
                        <option value="member">{t("members.member")}</option>
                        <option value="viewer">{t("members.viewer")}</option>
                      </select>
                      <Button variant="ghost" size="icon" className="h-8 w-8 text-muted-foreground hover:text-destructive" onClick={() => remove(m.user_id)}>
                        <Trash2 className="h-4 w-4" />
                      </Button>
                    </>
                  )}
                </div>
              </div>
            )
          })}
        </div>
      </Card>
    </div>
  )
}
