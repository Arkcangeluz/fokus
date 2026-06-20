"use client"

import { useEffect, useState } from "react"

import { useTranslation } from "@/lib/i18n/language-provider"
import api from "@/lib/api-client"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Button } from "@/components/ui/button"
import { MessageSquare, CheckCheck, Bell, Inbox, FolderKanban, FileText } from "lucide-react"

type FeedTask = {
  _id: string
  title: string
  project_id: string
  project_name?: string
  workspace_id: string
  status: string
  comments: { id: string; user_name: string; content: string; created_at: string }[]
}

export default function NotificationsPage() {
  const { t } = useTranslation()
  const [tasks, setTasks] = useState<FeedTask[]>([])
  const [loading, setLoading] = useState(true)

  const load = () => {
    api.get("/api/v1/feed/tasks").then((res) => {
      setTasks(res.data)
      setLoading(false)
    }).catch(() => setLoading(false))
  }

  useEffect(() => { load() }, [])

  const markAllRead = async () => {
    try {
      await api.put("/api/v1/notifications/read-all")
      load()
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
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-6">
        <div>
          <h1 className="text-2xl md:text-3xl font-bold">{t("notifications.title")}</h1>
          <p className="text-muted-foreground mt-1">{t("notifications.subtitle")}</p>
        </div>
        {tasks.length > 0 && (
          <Button variant="outline" onClick={markAllRead} className="w-full sm:w-auto">
            <CheckCheck className="h-4 w-4 mr-2" /> {t("notifications.mark_all_read")}
          </Button>
        )}
      </div>

      <div className="space-y-3">
        {tasks.length === 0 ? (
          <Card className="border-0 shadow-md">
            <CardContent className="text-center py-16">
              <div className="inline-flex items-center justify-center w-14 h-14 rounded-2xl bg-primary/10 mb-4">
                <Inbox className="h-7 w-7 text-primary" />
              </div>
              <p className="text-muted-foreground">{t("notifications.empty")}</p>
            </CardContent>
          </Card>
        ) : (
          tasks.map((task, i) => (
            <Card key={task._id} className="border-0 shadow-sm hover:shadow-md transition-all duration-200" style={{ animationDelay: `${i * 50}ms` }}>
              <CardHeader className="pb-3">
                <CardTitle className="text-base flex items-center gap-2">
                  <span className="flex items-center justify-center w-7 h-7 rounded-lg bg-primary/10">
                    <MessageSquare className="h-3.5 w-3.5 text-primary" />
                  </span>
                  {task.title}
                </CardTitle>
                <div className="flex items-center gap-3 text-xs text-muted-foreground mt-1">
                  <span className="flex items-center gap-1">
                    <FolderKanban className="h-3 w-3" />
                    {task.project_name || "Unknown project"}
                  </span>
                  <span className="flex items-center gap-1">
                    <FileText className="h-3 w-3" />
                    {task.title}
                  </span>
                </div>
              </CardHeader>
              <CardContent>
                {task.comments && task.comments.length > 0 ? (
                  <div className="space-y-3">
                    {task.comments.slice().reverse().map((c) => (
                      <div key={c.id} className="flex gap-3 py-2">
                        <div className="flex items-center justify-center w-7 h-7 rounded-full bg-primary/10 text-primary font-semibold text-[10px] flex-shrink-0 mt-0.5">
                          {c.user_name.charAt(0).toUpperCase()}
                        </div>
                        <div className="min-w-0 flex-1">
                          <div className="flex items-center gap-2">
                            <span className="font-medium text-foreground text-sm">{c.user_name}</span>
                            <span className="text-[10px] text-muted-foreground/50">{new Date(c.created_at).toLocaleString()}</span>
                          </div>
                          <p className="text-sm text-muted-foreground mt-0.5">{c.content}</p>
                        </div>
                      </div>
                    ))}
                  </div>
                ) : (
                  <p className="text-sm text-muted-foreground">{t("notifications.no_comments")}</p>
                )}
              </CardContent>
            </Card>
          ))
        )}
      </div>
    </div>
  )
}
