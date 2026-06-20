"use client"

import { useEffect, useState } from "react"
import Link from "next/link"
import { useParams } from "next/navigation"
import { useAuth } from "@/lib/auth-context"
import api from "@/lib/api-client"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Plus, Trash2, Kanban, FolderKanban, Calendar, Users, X, Check, Folder } from "lucide-react"
import { useTranslation } from "@/lib/i18n/language-provider"
import { formatDate } from "@/lib/utils"

type Project = {
  _id: string
  name: string
  description?: string
  key?: string
  created_at: string
  participants?: { user_id: string; user_name: string; role: string }[]
}

export default function ProjectsPage() {
  const { t, language } = useTranslation()
  const { id } = useParams()
  const { user } = useAuth()
  const [projects, setProjects] = useState<Project[]>([])
  const [showCreate, setShowCreate] = useState(false)
  const [name, setName] = useState("")
  const [desc, setDesc] = useState("")
  const [managePid, setManagePid] = useState<string | null>(null)
  const [workspaceMembers, setWorkspaceMembers] = useState<{ user_id: string; full_name?: string; email: string }[]>([])
  const [selectedParticipants, setSelectedParticipants] = useState<string[]>([])
  const [isWsOwner, setIsWsOwner] = useState(false)

  const load = () => api.get(`/api/v1/workspaces/${id}/projects`).then((res) => setProjects(res.data)).catch(() => {})
  useEffect(() => { load() }, [id])

  useEffect(() => {
    api.get(`/api/v1/workspaces/${id}`).then((res) => {
      setIsWsOwner(res.data.owner_id === user?._id)
    }).catch(() => {})
  }, [id, user])

  const loadMembers = async () => {
    const res = await api.get(`/api/v1/workspaces/${id}/members`)
    setWorkspaceMembers(res.data)
  }

  const openManage = (p: Project) => {
    setManagePid(p._id)
    setSelectedParticipants((p.participants || []).map((pt) => pt.user_id))
    loadMembers()
  }

  const saveParticipants = async () => {
    if (!managePid) return
    const proj = projects.find((p) => p._id === managePid)
    if (!proj) return
    const participants = selectedParticipants.map((uid) => {
      const m = workspaceMembers.find((wm) => wm.user_id === uid)
      const existing = (proj.participants || []).find((pt) => pt.user_id === uid)
      return { user_id: uid, user_name: existing?.user_name || m?.full_name || m?.email || uid, role: existing?.role || "member" }
    })
    await api.patch(`/api/v1/workspaces/${id}/projects/${managePid}/participants`, participants)
    setManagePid(null)
    load()
  }

  const create = async (e: React.FormEvent) => {
    e.preventDefault()
    try {
      await api.post(`/api/v1/workspaces/${id}/projects`, { name, description: desc })
      setName("")
      setDesc("")
      setShowCreate(false)
      load()
    } catch {}
  }

  const del = async (pid: string) => {
    try {
      await api.delete(`/api/v1/workspaces/${id}/projects/${pid}`)
      load()
    } catch {}
  }

  return (
    <div className="animate-in">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-6">
        <div>
          <h1 className="text-2xl md:text-3xl font-bold">{t("projects.title")}</h1>
          <p className="text-muted-foreground mt-1">{t("projects.count", { count: projects.length })}</p>
        </div>
        {isWsOwner && (
          <Button onClick={() => setShowCreate(true)} className="w-full sm:w-auto shadow-lg shadow-primary/20">
            <Plus className="h-4 w-4 mr-2" /> {t("projects.new_project")}
          </Button>
        )}
      </div>

      {showCreate && (
        <Card className="mb-6 border-0 shadow-xl shadow-violet-500/5 animate-slide-up">
          <CardHeader>
            <CardTitle className="text-lg">{t("projects.new_project_title")}</CardTitle>
          </CardHeader>
          <CardContent>
            <form onSubmit={create} className="space-y-4">
              <Input value={name} onChange={(e) => setName(e.target.value)} placeholder={t("projects.project_name")} required />
              <Input value={desc} onChange={(e) => setDesc(e.target.value)} placeholder={t("projects.description")} />
              <div className="flex flex-col sm:flex-row gap-2">
                <Button type="submit">{t("projects.create")}</Button>
                <Button type="button" variant="outline" onClick={() => setShowCreate(false)}>{t("projects.cancel")}</Button>
              </div>
            </form>
          </CardContent>
        </Card>
      )}

      {projects.length === 0 && !showCreate && (
        <Card className="text-center py-12 border-0 shadow-md">
          <CardContent>
            <div className="inline-flex items-center justify-center w-14 h-14 rounded-2xl bg-primary/10 mb-4">
              <FolderKanban className="h-7 w-7 text-primary" />
            </div>
            <p className="text-muted-foreground">{t("projects.empty")}</p>
          </CardContent>
        </Card>
      )}

      <div className="grid gap-4 grid-cols-1 sm:grid-cols-2 lg:grid-cols-3">
        {projects.map((p, i) => (
          <Card key={p._id} className="group border-0 shadow-md hover:shadow-lg transition-all duration-300 hover:-translate-y-0.5" style={{ animationDelay: `${i * 60}ms` }}>
            <CardHeader className="flex flex-row items-start justify-between pb-2">
              <div className="flex items-center gap-3 min-w-0">
                <div className="flex items-center justify-center w-10 h-10 rounded-xl bg-indigo-100 dark:bg-indigo-900/30 text-indigo-600 dark:text-indigo-400 flex-shrink-0">
                  <Folder className="h-5 w-5" />
                </div>
                <CardTitle className="text-lg truncate group-hover:text-primary transition-colors">{p.name}</CardTitle>
              </div>
              <Button variant="ghost" size="icon" className="h-8 w-8 text-muted-foreground hover:text-destructive opacity-0 group-hover:opacity-100 transition-opacity" onClick={() => del(p._id)}>
                <Trash2 className="h-4 w-4" />
              </Button>
            </CardHeader>
            <CardContent>
              {p.description && <p className="text-sm text-muted-foreground mb-3 line-clamp-2">{p.description}</p>}
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <span className="flex items-center gap-1.5 text-xs text-muted-foreground">
                    <Calendar className="h-3 w-3" />
                    {formatDate(p.created_at, language)}
                  </span>
                  <span className="text-xs text-muted-foreground">·</span>
                  {isWsOwner && <button onClick={() => openManage(p)} className="flex items-center gap-1 text-xs text-muted-foreground hover:text-primary transition-colors">
                    <Users className="h-3 w-3" />
                    {(p.participants || []).length}
                  </button>}
                </div>
                <Link href={`/workspaces/${id}/projects/${p._id}/board`} className="inline-flex items-center gap-1.5 text-sm font-medium text-primary hover:text-primary/80 transition-colors">
                  <Kanban className="h-3.5 w-3.5" />
                  {t("projects.view_board")}
                </Link>
              </div>
            </CardContent>
          </Card>
        ))}
      </div>

      {managePid && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
          <Card className="w-full max-w-md">
            <CardHeader className="flex flex-row items-center justify-between">
              <CardTitle className="text-lg">{t("projects.manage_participants")}</CardTitle>
              <Button variant="ghost" size="icon" onClick={() => setManagePid(null)}><X className="h-4 w-4" /></Button>
            </CardHeader>
            <CardContent>
              <div className="space-y-2 max-h-80 overflow-y-auto">
                {workspaceMembers.map((m) => {
                  const isSelected = selectedParticipants.includes(m.user_id)
                  return (
                    <div key={m.user_id} onClick={() => setSelectedParticipants((prev) => prev.includes(m.user_id) ? prev.filter((uid) => uid !== m.user_id) : [...prev, m.user_id])} className={`flex items-center gap-3 p-3 rounded-lg border cursor-pointer transition-colors ${isSelected ? "border-primary bg-primary/5" : "border-border hover:bg-accent"}`}>
                      <div className={`w-5 h-5 rounded border-2 flex items-center justify-center transition-colors ${isSelected ? "bg-primary border-primary" : "border-muted-foreground"}`}>
                        {isSelected && <Check className="h-3 w-3 text-white" />}
                      </div>
                      <span className="text-sm font-medium">{m.full_name || m.email}</span>
                    </div>
                  )
                })}
              </div>
              <div className="flex gap-2 mt-4">
                <Button onClick={saveParticipants} className="flex-1">{t("common.save")}</Button>
                <Button variant="outline" onClick={() => setManagePid(null)} className="flex-1">{t("projects.cancel")}</Button>
              </div>
            </CardContent>
          </Card>
        </div>
      )}
    </div>
  )
}
