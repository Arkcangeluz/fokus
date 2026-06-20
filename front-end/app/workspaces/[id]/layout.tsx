"use client"

import { useEffect, useState } from "react"
import { useAuth } from "@/lib/auth-context"
import { useTranslation } from "@/lib/i18n/language-provider"
import { LanguageSwitcher } from "@/components/language-switcher"
import { ThemeToggle } from "@/components/ui/theme-toggle"
import { WebSocketProvider } from "@/lib/websocket-provider"
import api from "@/lib/api-client"
import { Button } from "@/components/ui/button"
import Link from "next/link"
import { useRouter, usePathname } from "next/navigation"
import { ArrowLeft, Kanban, BarChart3, Settings, Users, ListTodo, LogOut, Menu, X, Bell, LayoutDashboard } from "lucide-react"

type Workspace = {
  _id: string
  name: string
  description?: string
  plan: string
  member_count: number
}

export default function WorkspaceLayout({ children, params }: { children: React.ReactNode; params: { id: string } }) {
  const { t } = useTranslation()
  const { user, logout } = useAuth()
  const [ws, setWs] = useState<Workspace | null>(null)
  const [sidebarOpen, setSidebarOpen] = useState(false)
  const [unreadNotifs, setUnreadNotifs] = useState(0)
  const router = useRouter()
  const pathname = usePathname()
  const wsId = params.id

  useEffect(() => {
    api.get(`/api/v1/workspaces/${wsId}`).then((res) => setWs(res.data)).catch(() => router.push("/dashboard"))
  }, [wsId, router])

  useEffect(() => {
    const fetch = () => api.get("/api/v1/notifications/unread-count").then((r) => setUnreadNotifs(r.data.count)).catch(() => {})
    fetch()
    const interval = setInterval(fetch, 30000)
    return () => clearInterval(interval)
  }, [wsId])

  useEffect(() => {
    setSidebarOpen(false)
  }, [wsId, pathname])

  if (!ws) return (
    <div className="min-h-screen flex items-center justify-center bg-gradient-to-br from-violet-50 via-white to-indigo-50 dark:from-slate-950 dark:via-slate-900 dark:to-indigo-950">
      <div className="flex items-center gap-3 text-muted-foreground">
        <span className="h-5 w-5 rounded-full border-2 border-primary/30 border-t-primary animate-spin" />
        <span>{t("common.loading")}</span>
      </div>
    </div>
  )

  const navItems = [
    { href: `/workspaces/${wsId}`, label: t("workspace.overview"), icon: LayoutDashboard },
    { href: `/workspaces/${wsId}/board`, label: t("workspace.board"), icon: Kanban },
    { href: `/workspaces/${wsId}/projects`, label: t("workspace.projects"), icon: ListTodo },
    { href: `/workspaces/${wsId}/notifications`, label: t("workspace.notifications"), icon: Bell, badge: unreadNotifs },
    { href: `/workspaces/${wsId}/metrics`, label: t("workspace.metrics"), icon: BarChart3 },
    { href: `/workspaces/${wsId}/members`, label: t("workspace.members"), icon: Users },
    { href: `/workspaces/${wsId}/settings`, label: t("workspace.settings"), icon: Settings },
  ]

  return (
    <div className="h-full bg-gradient-to-br from-violet-50 via-white to-indigo-50 dark:from-slate-950 dark:via-slate-900 dark:to-indigo-950">
      <div className="absolute inset-0 bg-grid opacity-[0.02] dark:opacity-[0.03] pointer-events-none" />

      <div className="lg:hidden fixed top-0 left-0 right-0 z-30 flex items-center justify-between h-14 px-4 border-b bg-white/80 dark:bg-slate-950/80 backdrop-blur-xl">
        <button onClick={() => setSidebarOpen(!sidebarOpen)} className="p-2 -ml-2 hover:bg-accent rounded-lg transition-colors">
          {sidebarOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
        </button>
        <div className="flex items-center gap-2">
          <div className="w-2 h-2 rounded-full bg-primary" />
          <h2 className="text-sm font-bold truncate">{ws.name}</h2>
        </div>
        <div className="flex items-center gap-1">
          <ThemeToggle />
          <LanguageSwitcher />
          <Button variant="ghost" size="icon" className="h-8 w-8 text-muted-foreground" onClick={logout}>
            <LogOut className="h-4 w-4" />
          </Button>
        </div>
      </div>

      {sidebarOpen && (
        <div className="lg:hidden fixed inset-0 z-20 bg-black/40 backdrop-blur-sm" onClick={() => setSidebarOpen(false)} />
      )}

      <aside className={`fixed top-0 left-0 z-30 h-full w-64 border-r bg-white/80 dark:bg-slate-950/80 backdrop-blur-xl transition-all duration-300 lg:translate-x-0 ${sidebarOpen ? "translate-x-0" : "-translate-x-full"}`}>
        <div className="p-5 border-b">
          <Link href="/dashboard" className="group flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground mb-3 transition-colors">
            <ArrowLeft className="h-4 w-4 group-hover:-translate-x-1 transition-transform" />
            {t("workspace.all_workspaces")}
          </Link>
          <div className="flex items-center gap-3">
            <div className="flex items-center justify-center w-9 h-9 rounded-xl bg-gradient-primary shadow-sm">
              <span className="text-sm font-bold text-white">{ws.name.charAt(0).toUpperCase()}</span>
            </div>
            <div className="min-w-0">
              <h2 className="text-base font-bold truncate">{ws.name}</h2>
              <p className="text-xs text-muted-foreground capitalize">{ws.plan} {t("workspace.plan")}</p>
            </div>
          </div>
        </div>
        <nav className="p-3 space-y-1">
          {navItems.map((item) => {
            const Icon = item.icon
            const isActive = item.href === pathname || (item.href !== `/workspaces/${wsId}` && pathname?.startsWith(item.href))
            return (
              <Link
                key={item.href}
                href={item.href}
                className={`flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm transition-all duration-200 ${
                  isActive
                    ? "bg-primary/10 text-primary font-medium shadow-sm"
                    : "text-muted-foreground hover:text-foreground hover:bg-accent"
                }`}
                onClick={() => setSidebarOpen(false)}
              >
                <Icon className={`h-4 w-4 ${isActive ? "text-primary" : ""}`} />
                <span className="flex-1">{item.label}</span>
                {(item as any).badge > 0 && (
                  <span className="px-1.5 py-0.5 rounded-full text-[10px] font-bold bg-destructive text-destructive-foreground shadow-sm">
                    {item.badge}
                  </span>
                )}
              </Link>
            )
          })}
        </nav>
        <div className="absolute bottom-0 left-0 right-0 p-4 border-t bg-white/50 dark:bg-slate-950/50 hidden lg:block">
          <div className="flex items-center justify-between">
            <span className="text-sm text-muted-foreground truncate">{user?.email}</span>
            <div className="flex items-center gap-1 flex-shrink-0">
              <ThemeToggle />
              <LanguageSwitcher />
              <Button variant="ghost" size="icon" className="h-8 w-8 text-muted-foreground" onClick={logout}>
                <LogOut className="h-4 w-4" />
              </Button>
            </div>
          </div>
        </div>
      </aside>

      <main className="lg:ml-64 pt-14 lg:pt-0 h-full flex flex-col">
        <div className="p-4 md:p-8 flex-1 flex flex-col min-h-0">
          <WebSocketProvider workspaceId={wsId}>
            {children}
          </WebSocketProvider>
        </div>
      </main>
    </div>
  )
}
