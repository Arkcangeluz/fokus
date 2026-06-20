"use client"

import { useEffect, useState } from "react"
import { useParams } from "next/navigation"
import { useTranslation } from "@/lib/i18n/language-provider"
import api from "@/lib/api-client"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer, Legend, ScatterChart, Scatter, LineChart, Line } from "recharts"
import { BarChart3, Activity, Gauge } from "lucide-react"

export default function MetricsPage() {
  const { t } = useTranslation()
  const { id } = useParams()
  const [projects, setProjects] = useState<any[]>([])
  const [selectedProjectId, setSelectedProjectId] = useState<string>("")
  const [cfdData, setCfdData] = useState<any[]>([])
  const [cfdColumns, setCfdColumns] = useState<string[]>([])
  const [cycleData, setCycleData] = useState<any[]>([])
  const [avgCycle, setAvgCycle] = useState(0)
  const [throughputData, setThroughputData] = useState<any[]>([])

  useEffect(() => {
    api.get(`/api/v1/workspaces/${id}/projects`).then((res) => {
      setProjects(res.data)
    }).catch(() => {})
  }, [id])

  useEffect(() => {
    if (!selectedProjectId) return
    Promise.all([
      api.get(`/api/v1/workspaces/${id}/metrics/cfd`, { params: { project_id: selectedProjectId } }),
      api.get(`/api/v1/workspaces/${id}/metrics/cycle-time`, { params: { project_id: selectedProjectId, limit: 50 } }),
      api.get(`/api/v1/workspaces/${id}/metrics/throughput`, { params: { project_id: selectedProjectId } }),
    ]).then(([cfd, cycle, tp]) => {
      setCfdColumns(cfd.data?.columns || [])
      setCfdData(cfd.data?.data || [])
      setCycleData(cycle.data?.tasks || [])
      setAvgCycle(cycle.data?.average_hours || 0)
      setThroughputData(tp.data?.data || [])
    }).catch(() => {})
  }, [id, selectedProjectId])

  const COLORS = ["#6366f1", "#3b82f6", "#f59e0b", "#10b981", "#ef4444"]

  return (
    <div className="animate-in">
      <div className="mb-6">
        <h1 className="text-2xl md:text-3xl font-bold">{t("metrics.title")}</h1>
        <p className="text-muted-foreground mt-1">Track your team&apos;s performance</p>
        <div className="mt-3">
          <select
            value={selectedProjectId}
            onChange={(e) => setSelectedProjectId(e.target.value)}
            className="flex h-10 rounded-xl border-2 border-input bg-background/50 px-3 text-sm focus:outline-none focus:ring-2 focus:ring-ring/20 focus:border-primary transition-all max-w-xs"
          >
            <option value="">{t("board.select_project")}</option>
            {projects.map((p) => (
              <option key={p._id} value={p._id}>{p.name}</option>
            ))}
          </select>
        </div>
      </div>

      <div className="grid gap-6 mb-6">
        <Card className="border-0 shadow-md">
          <CardHeader>
            <div className="flex items-center gap-2">
              <Activity className="h-4 w-4 text-primary" />
              <CardTitle className="text-base">{t("metrics.cfd")}</CardTitle>
            </div>
          </CardHeader>
          <CardContent>
            {cfdData.length > 0 && cfdColumns.length > 0 ? (
              <ResponsiveContainer width="100%" height={320}>
                <LineChart data={cfdData}>
                  <CartesianGrid strokeDasharray="3 3" stroke="hsl(var(--border))" />
                  <XAxis dataKey="date" tick={{ fontSize: 11 }} tickFormatter={(v) => v?.slice(5, 10) || ""} tickLine={false} />
                  <YAxis tick={{ fontSize: 11 }} tickLine={false} axisLine={false} />
                  <Tooltip
                    contentStyle={{
                      borderRadius: "12px",
                      border: "1px solid hsl(var(--border))",
                      boxShadow: "0 4px 20px rgba(0,0,0,0.08)",
                    }}
                  />
                  <Legend />
                  {cfdColumns.map((col, i) => (
                    <Line
                      key={col}
                      type="monotone"
                      dataKey={col}
                      stroke={COLORS[i % COLORS.length]}
                      strokeWidth={2}
                      dot={false}
                    />
                  ))}
                </LineChart>
              </ResponsiveContainer>
            ) : (
              <div className="text-center py-12">
                <BarChart3 className="h-10 w-10 mx-auto text-muted-foreground/50 mb-3" />
                <p className="text-sm text-muted-foreground">{t("metrics.no_data")}</p>
              </div>
            )}
          </CardContent>
        </Card>

        <div className="grid gap-6 md:grid-cols-2">
          <Card className="border-0 shadow-md">
            <CardHeader>
              <div className="flex items-center gap-2">
                <Gauge className="h-4 w-4 text-primary" />
                <CardTitle className="text-base">
                  {t("metrics.cycle_time")}
                  <span className="text-sm font-normal text-muted-foreground ml-2">(avg {avgCycle}h)</span>
                </CardTitle>
              </div>
            </CardHeader>
            <CardContent>
              {cycleData.length > 0 ? (
                <ResponsiveContainer width="100%" height={300}>
                  <ScatterChart>
                    <CartesianGrid strokeDasharray="3 3" stroke="hsl(var(--border))" />
                    <XAxis dataKey="cycle_time_hours" name="Hours" tick={{ fontSize: 11 }} tickLine={false} />
                    <YAxis dataKey="cycle_time_hours" name="" hide />
                    <Tooltip
                      contentStyle={{
                        borderRadius: "12px",
                        border: "1px solid hsl(var(--border))",
                        boxShadow: "0 4px 20px rgba(0,0,0,0.08)",
                      }}
                      formatter={(v: any) => [`${v}h`, "Cycle Time"]}
                    />
                    <Scatter data={cycleData} fill="#6366f1" />
                  </ScatterChart>
                </ResponsiveContainer>
              ) : (
                <div className="text-center py-12">
                  <p className="text-sm text-muted-foreground">{t("metrics.no_data")}</p>
                </div>
              )}
            </CardContent>
          </Card>

          <Card className="border-0 shadow-md">
            <CardHeader>
              <div className="flex items-center gap-2">
                <BarChart3 className="h-4 w-4 text-primary" />
                <CardTitle className="text-base">{t("metrics.throughput")}</CardTitle>
              </div>
            </CardHeader>
            <CardContent>
              {throughputData.length > 0 ? (
                <ResponsiveContainer width="100%" height={300}>
                  <BarChart data={throughputData}>
                    <CartesianGrid strokeDasharray="3 3" stroke="hsl(var(--border))" />
                    <XAxis dataKey="week" tick={{ fontSize: 11 }} tickFormatter={(v) => v?.slice(5, 10) || ""} tickLine={false} />
                    <YAxis tick={{ fontSize: 11 }} tickLine={false} axisLine={false} />
                    <Tooltip
                      contentStyle={{
                        borderRadius: "12px",
                        border: "1px solid hsl(var(--border))",
                        boxShadow: "0 4px 20px rgba(0,0,0,0.08)",
                      }}
                    />
                    <Bar dataKey="completed" fill="#6366f1" radius={[6, 6, 0, 0]} />
                  </BarChart>
                </ResponsiveContainer>
              ) : (
                <div className="text-center py-12">
                  <p className="text-sm text-muted-foreground">{t("metrics.no_data")}</p>
                </div>
              )}
            </CardContent>
          </Card>
        </div>
      </div>
    </div>
  )
}
