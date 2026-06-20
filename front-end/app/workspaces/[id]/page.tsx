"use client"

import { useEffect, useState } from "react"
import { useParams } from "next/navigation"
import { useTranslation } from "@/lib/i18n/language-provider"
import api from "@/lib/api-client"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Kanban, BarChart3, Clock, Users } from "lucide-react"

export default function WorkspaceOverview() {
  const { t } = useTranslation()
  const { id } = useParams()
  const [stats, setStats] = useState<any>({})

  useEffect(() => {
    Promise.all([
      api.get(`/api/v1/workspaces/${id}`),
      api.get(`/api/v1/workspaces/${id}/projects`),
      api.get(`/api/v1/workspaces/${id}/metrics/cycle-time?limit=100`),
      api.get(`/api/v1/workspaces/${id}/metrics/throughput`),
    ]).then(([ws, projects, cycle, throughput]) => {
      setStats({
        name: ws.data.name,
        description: ws.data.description,
        plan: ws.data.plan,
        projectCount: projects.data.length,
        memberCount: ws.data.member_count,
        avgCycleTime: cycle.data?.average_hours || 0,
        weeklyThroughput: throughput.data?.data?.slice(-1)?.[0]?.completed || 0,
        mana: ws.data.mana || 0,
      })
    }).catch(() => {})
  }, [id])

  const items = [
    { title: t("overview.projects"), value: stats.projectCount || 0, icon: Kanban, iconColor: "text-indigo-500", bg: "bg-indigo-100 dark:bg-indigo-900/30" },
    { title: t("overview.members"), value: stats.memberCount || 0, icon: Users, iconColor: "text-teal-500", bg: "bg-teal-100 dark:bg-teal-900/30" },
    { title: t("overview.cycle_time"), value: stats.avgCycleTime ? `${Math.round(stats.avgCycleTime)}h` : "-", icon: Clock, iconColor: "text-purple-500", bg: "bg-purple-100 dark:bg-purple-900/30" },
    { title: t("overview.weekly_throughput"), value: stats.weeklyThroughput || 0, icon: BarChart3, iconColor: "text-orange-500", bg: "bg-orange-100 dark:bg-orange-900/30" },
  ]

  const planColors: Record<string, string> = {
    free: "bg-zinc-100 text-zinc-700 dark:bg-zinc-800 dark:text-zinc-300",
    pro: "bg-violet-100 text-violet-700 dark:bg-violet-900/50 dark:text-violet-300",
    enterprise: "bg-amber-100 text-amber-700 dark:bg-amber-900/50 dark:text-amber-300",
  }

  return (
    <div>
      <div className="mb-8">
        <div className="flex items-center gap-3 mb-1">
          <div className="flex items-center justify-center w-10 h-10 rounded-xl bg-gradient-primary shadow-sm">
            <span className="text-lg font-bold text-white">{stats.name?.charAt(0).toUpperCase()}</span>
          </div>
          <div>
            <h1 className="text-2xl md:text-3xl font-bold">{stats.name}</h1>
            <p className="text-sm text-muted-foreground">{stats.description}</p>
          </div>
          <span className={`ml-auto px-2.5 py-1 rounded-full text-[10px] font-semibold uppercase tracking-wider ${planColors[stats.plan] || planColors.free}`}>
            {stats.plan}
          </span>
        </div>
      </div>

      <div className="grid gap-4 grid-cols-2 lg:grid-cols-4 mb-8">
        {items.map((item, i) => {
          const Icon = item.icon
          return (
            <Card key={item.title} className="border-0 shadow-md hover:shadow-lg hover:-translate-y-0.5 transition-all duration-300" style={{ animationDelay: `${i * 80}ms` }}>
              <CardContent className="p-5">
                <div className="flex items-center justify-between mb-3">
                  <CardTitle className="text-sm font-medium text-muted-foreground">{item.title}</CardTitle>
                  <div className={`p-2.5 rounded-xl ${item.bg}`}>
                    <Icon className={`h-4 w-4 ${item.iconColor}`} />
                  </div>
                </div>
                <div className={`text-3xl font-bold ${item.iconColor}`}>{item.value}</div>
              </CardContent>
            </Card>
          )
        })}
      </div>
    </div>
  )
}
