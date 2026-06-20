"use client"

import { useEffect, useState } from "react"
import { useAuth } from "@/lib/auth-context"
import { useTranslation } from "@/lib/i18n/language-provider"
import { LanguageSwitcher } from "@/components/language-switcher"
import { ThemeToggle } from "@/components/ui/theme-toggle"
import api from "@/lib/api-client"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Plus, LayoutDashboard, Users, Sparkles, LogOut, CheckSquare, ArrowRight } from "lucide-react"
import Link from "next/link"
import { useRouter } from "next/navigation"

type Workspace = {
  _id: string
  name: string
  description?: string
  plan: string
  member_count: number
}

export default function DashboardPage() {
  const { t } = useTranslation()
  const { user, loading, logout } = useAuth()
  const [workspaces, setWorkspaces] = useState<Workspace[]>([])
  const [showCreate, setShowCreate] = useState(false)
  const [newName, setNewName] = useState("")
  const [newDesc, setNewDesc] = useState("")
  const router = useRouter()

  useEffect(() => {
    api.get("/api/v1/workspaces").then((res) => setWorkspaces(res.data)).catch(() => {})
  }, [])

  const createWorkspace = async (e: React.FormEvent) => {
    e.preventDefault()
    try {
      const res = await api.post("/api/v1/workspaces", { name: newName, description: newDesc })
      setWorkspaces([...workspaces, res.data])
      setShowCreate(false)
      setNewName("")
      setNewDesc("")
      router.push(`/workspaces/${res.data._id}`)
    } catch {}
  }

  if (loading) return (
    <div className="min-h-screen flex items-center justify-center bg-gradient-to-br from-violet-50 via-white to-indigo-50 dark:from-slate-950 dark:via-slate-900 dark:to-indigo-950">
      <div className="flex items-center gap-3 text-muted-foreground">
        <span className="h-5 w-5 rounded-full border-2 border-primary/30 border-t-primary animate-spin" />
        <span>{t("common.loading")}</span>
      </div>
    </div>
  )

  return (
    <div className="min-h-screen bg-gradient-to-br from-violet-50 via-white to-indigo-50 dark:from-slate-950 dark:via-slate-900 dark:to-indigo-950">
      <div className="absolute inset-0 bg-grid opacity-[0.02] dark:opacity-[0.03] pointer-events-none" />
      <div className="absolute top-0 left-1/2 -translate-x-1/2 w-[1000px] h-[500px] bg-gradient-radial from-violet-500/8 via-transparent to-transparent dark:from-violet-500/5 pointer-events-none" />

      <header className="relative border-b bg-white/70 dark:bg-slate-950/70 backdrop-blur-xl">
        <div className="max-w-7xl mx-auto px-4 md:px-6 h-14 md:h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="flex items-center justify-center w-8 h-8 rounded-lg bg-gradient-primary shadow-sm">
              <span className="text-xs font-bold text-white">TM</span>
            </div>
            <h1 className="text-lg md:text-xl font-bold">{t("dashboard.title")}</h1>
          </div>
          <div className="flex items-center gap-2 md:gap-3">
            <div className="hidden sm:flex items-center gap-2 text-sm text-muted-foreground bg-secondary/50 px-3 py-1.5 rounded-full">
              <Sparkles className="h-3.5 w-3.5 text-yellow-500" />
              <span className="font-medium">{user?.mana || 0}</span>
              <span className="text-xs">{t("common.mana")}</span>
            </div>
            <Link href="/habits" className="hidden sm:flex items-center gap-1.5 text-sm text-muted-foreground hover:text-foreground transition-colors px-3 py-1.5 rounded-full hover:bg-secondary/50">
              <CheckSquare className="h-3.5 w-3.5" />
              <span>{t("dashboard.habits")}</span>
            </Link>
            <ThemeToggle />
            <LanguageSwitcher />
            <span className="hidden md:block text-sm text-muted-foreground border-l pl-3 ml-1">{user?.email}</span>
            <Button variant="ghost" size="icon" className="h-8 w-8 text-muted-foreground" onClick={logout}>
              <LogOut className="h-4 w-4" />
            </Button>
          </div>
        </div>
      </header>

      <main className="relative max-w-7xl mx-auto px-4 md:px-6 py-6 md:py-8 animate-in">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-8">
          <div>
            <h2 className="text-2xl md:text-3xl font-bold tracking-tight">{t("dashboard.workspaces_title")}</h2>
            <p className="text-sm md:text-base text-muted-foreground mt-1">{t("dashboard.workspaces_subtitle")}</p>
          </div>
          <Button onClick={() => setShowCreate(true)} className="w-full sm:w-auto shadow-lg shadow-primary/20">
            <Plus className="h-4 w-4 mr-2" /> {t("dashboard.new_workspace")}
          </Button>
        </div>

        {showCreate && (
          <Card className="mb-8 border-0 shadow-xl shadow-violet-500/5 animate-slide-up">
            <CardHeader>
              <CardTitle className="text-lg">{t("dashboard.create_workspace")}</CardTitle>
            </CardHeader>
            <CardContent>
              <form onSubmit={createWorkspace} className="space-y-4">
                <Input value={newName} onChange={(e) => setNewName(e.target.value)} placeholder={t("dashboard.workspace_name_placeholder")} required />
                <Input value={newDesc} onChange={(e) => setNewDesc(e.target.value)} placeholder={t("dashboard.description_optional")} />
                <div className="flex flex-col sm:flex-row gap-2">
                  <Button type="submit">{t("dashboard.create")}</Button>
                  <Button type="button" variant="outline" onClick={() => setShowCreate(false)}>{t("dashboard.cancel")}</Button>
                </div>
              </form>
            </CardContent>
          </Card>
        )}

        {workspaces.length === 0 ? (
          <Card className="text-center py-12 md:py-16 border-0 shadow-xl shadow-violet-500/5">
            <CardContent>
              <div className="inline-flex items-center justify-center w-16 h-16 rounded-2xl bg-gradient-primary/10 mb-4">
                <LayoutDashboard className="h-8 w-8 text-primary" />
              </div>
              <h3 className="text-xl font-semibold mb-2">{t("dashboard.no_workspaces_title")}</h3>
              <p className="text-sm md:text-base text-muted-foreground mb-6 max-w-sm mx-auto">{t("dashboard.no_workspaces_desc")}</p>
              <Button onClick={() => setShowCreate(true)} className="shadow-lg shadow-primary/20">
                <Plus className="h-4 w-4 mr-2" /> {t("dashboard.create_first")}
              </Button>
            </CardContent>
          </Card>
        ) : (
          <div className="grid gap-4 grid-cols-1 sm:grid-cols-2 lg:grid-cols-3">
            {workspaces.map((ws, i) => (
              <Link key={ws._id} href={`/workspaces/${ws._id}`} style={{ animationDelay: `${i * 80}ms` }} className="animate-slide-up opacity-0 [animation-fill-mode:forwards]">
                <Card className="group cursor-pointer h-full border-0 shadow-md hover:shadow-xl transition-all duration-300 hover:-translate-y-1">
                  <div className="h-1.5 w-full rounded-t-xl bg-gradient-primary" />
                  <CardHeader>
                    <CardTitle className="text-lg group-hover:text-primary transition-colors">{ws.name}</CardTitle>
                  </CardHeader>
                  <CardContent>
                    {ws.description && (
                      <p className="text-sm text-muted-foreground mb-4 line-clamp-2">{ws.description}</p>
                    )}
                    <div className="flex items-center justify-between">
                      <div className="flex items-center gap-3 text-sm text-muted-foreground">
                        <span className="flex items-center gap-1.5">
                          <Users className="h-3.5 w-3.5" />
                          {ws.member_count}
                        </span>
                        <span className="px-2 py-0.5 rounded-full text-[10px] font-medium uppercase tracking-wider bg-primary/10 text-primary">
                          {ws.plan}
                        </span>
                      </div>
                      <ArrowRight className="h-4 w-4 text-muted-foreground group-hover:text-primary group-hover:translate-x-1 transition-all" />
                    </div>
                  </CardContent>
                </Card>
              </Link>
            ))}
          </div>
        )}
      </main>
    </div>
  )
}
