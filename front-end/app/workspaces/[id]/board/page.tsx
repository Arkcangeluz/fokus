"use client"

import { useEffect, useState } from "react"
import { useParams, useRouter } from "next/navigation"
import { useTranslation } from "@/lib/i18n/language-provider"
import api from "@/lib/api-client"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { Plus, FolderKanban } from "lucide-react"
import Link from "next/link"

type Project = {
  _id: string
  name: string
  description?: string
  created_at: string
}

const DEFAULT_COLUMNS = [
  { name: "Backlog", category: "backlog", position: 0, wip_limit: null, is_backlog: true, color: "#6B7280" },
  { name: "To Do", category: "todo", position: 1, wip_limit: 5, is_backlog: false, color: "#3B82F6" },
  { name: "In Progress", category: "in_progress", position: 2, wip_limit: 3, is_backlog: false, color: "#F59E0B" },
  { name: "Review", category: "review", position: 3, wip_limit: 3, is_backlog: false, color: "#8B5CF6" },
  { name: "Done", category: "done", position: 4, wip_limit: null, is_backlog: false, color: "#10B981" },
]

export default function BoardPickerPage() {
  const { t } = useTranslation()
  const { id } = useParams()
  const router = useRouter()
  const [projects, setProjects] = useState<Project[]>([])
  const [loading, setLoading] = useState(true)
  const [newProjectOpen, setNewProjectOpen] = useState(false)
  const [newProjectName, setNewProjectName] = useState("")

  useEffect(() => {
    api.get(`/api/v1/workspaces/${id}/projects`).then((res) => {
      setProjects(res.data)
      setLoading(false)
      if (res.data.length === 1) {
        router.replace(`/workspaces/${id}/projects/${res.data[0]._id}/board`)
      }
    }).catch(() => setLoading(false))
  }, [id, router])

  const seedProject = async () => {
    if (!newProjectName.trim()) return
    try {
      const res = await api.post(`/api/v1/workspaces/${id}/projects`, { name: newProjectName.trim() })
      const pid = res.data._id
      for (const col of DEFAULT_COLUMNS) {
        await api.post(`/api/v1/workspaces/${id}/columns`, { ...col, project_id: pid })
      }
      router.push(`/workspaces/${id}/projects/${pid}/board`)
    } catch {}
  }

  if (loading) return (
    <div className="flex items-center justify-center min-h-[40vh] text-muted-foreground">
      <div className="flex items-center gap-3">
        <span className="h-5 w-5 rounded-full border-2 border-primary/30 border-t-primary animate-spin" />
        <span>{t("common.loading")}</span>
      </div>
    </div>
  )

  return (
    <div className="animate-in">
      <div className="mb-6">
        <h1 className="text-2xl md:text-3xl font-bold">{t("board.title")}</h1>
        <p className="text-muted-foreground mt-1">{t("board.select_project")}</p>
      </div>

      {projects.length === 0 && (
        <div className="flex flex-col items-center justify-center min-h-[40vh] text-center gap-4">
          <div className="inline-flex items-center justify-center w-16 h-16 rounded-2xl bg-primary/10 mb-2">
            <FolderKanban className="h-8 w-8 text-primary" />
          </div>
          <h2 className="text-xl font-semibold">{t("board.no_project_title")}</h2>
          <p className="text-muted-foreground max-w-md">{t("board.no_project_desc")}</p>
          {newProjectOpen ? (
            <div className="flex flex-col sm:flex-row gap-2 w-full max-w-md">
              <Input value={newProjectName} onChange={(e) => setNewProjectName(e.target.value)} placeholder={t("board.project_name_placeholder")} />
              <div className="flex gap-2">
                <Button onClick={seedProject}>{t("board.create")}</Button>
                <Button variant="ghost" onClick={() => setNewProjectOpen(false)}>{t("board.cancel")}</Button>
              </div>
            </div>
          ) : (
            <Button onClick={() => setNewProjectOpen(true)} className="shadow-lg shadow-primary/20">
              <Plus className="h-4 w-4 mr-2" /> {t("board.new_project_button")}
            </Button>
          )}
        </div>
      )}

      {projects.length > 0 && (
        <div className="grid gap-4 grid-cols-1 sm:grid-cols-2 lg:grid-cols-3">
          {projects.map((p, i) => (
            <Link key={p._id} href={`/workspaces/${id}/projects/${p._id}/board`} style={{ animationDelay: `${i * 80}ms` }} className="animate-slide-up opacity-0 [animation-fill-mode:forwards]">
              <Card className="group cursor-pointer border-0 shadow-md hover:shadow-xl transition-all duration-300 hover:-translate-y-1 h-full">
                <div className="h-1 rounded-t-xl bg-gradient-primary" />
                <CardHeader>
                  <CardTitle className="text-lg group-hover:text-primary transition-colors">{p.name}</CardTitle>
                </CardHeader>
                <CardContent>
                  {p.description && <p className="text-sm text-muted-foreground mb-3 line-clamp-2">{p.description}</p>}
                  <p className="text-xs text-muted-foreground">
                    {t("projects.created")} {new Date(p.created_at).toLocaleDateString()}
                  </p>
                </CardContent>
              </Card>
            </Link>
          ))}
        </div>
      )}
    </div>
  )
}
