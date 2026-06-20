"use client"

import { useEffect, useState, useRef } from "react"
import { useParams } from "next/navigation"
import { useTranslation } from "@/lib/i18n/language-provider"
import api from "@/lib/api-client"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { toast } from "@/hooks/use-toast"
import { Settings2, Shield, Users, FolderKanban, Camera, Trash2, User } from "lucide-react"
import { useAuth } from "@/lib/auth-context"

export default function SettingsPage() {
  const { t } = useTranslation()
  const { id } = useParams()
  const { user, fetchUser } = useAuth()
  const [name, setName] = useState("")
  const [desc, setDesc] = useState("")
  const [plan, setPlan] = useState("free")
  const [features, setFeatures] = useState<any>(null)
  const [avatarUploading, setAvatarUploading] = useState(false)
  const fileInputRef = useRef<HTMLInputElement>(null)

  useEffect(() => {
    api.get(`/api/v1/workspaces/${id}`).then((res) => {
      setName(res.data.name)
      setDesc(res.data.description || "")
    })
    api.get(`/api/v1/workspaces/${id}/features`).then((res) => {
      setPlan(res.data.plan)
      setFeatures(res.data)
    })
  }, [id])

  const update = async (e: React.FormEvent) => {
    e.preventDefault()
    try {
      await api.put(`/api/v1/workspaces/${id}`, { name, description: desc })
      toast({ title: t("settings.updated") })
    } catch {}
  }

  const handleAvatarUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    setAvatarUploading(true)
    try {
      const formData = new FormData()
      formData.append("file", file)
      const res = await api.post("/api/v1/auth/avatar", formData)
      if (res.data?.avatar_url) {
        fetchUser()
        toast({ title: "Avatar updated" })
      }
    } catch {
      toast({ title: "Failed to upload avatar", variant: "destructive" })
    } finally {
      setAvatarUploading(false)
    }
  }

  const handleAvatarDelete = async () => {
    try {
      await api.delete("/api/v1/auth/avatar")
      fetchUser()
      toast({ title: "Avatar removed" })
    } catch {
      toast({ title: "Failed to remove avatar", variant: "destructive" })
    }
  }

  const planColors: Record<string, string> = {
    free: "bg-zinc-100 text-zinc-700 dark:bg-zinc-800 dark:text-zinc-300",
    pro: "bg-violet-100 text-violet-700 dark:bg-violet-900/50 dark:text-violet-300",
    enterprise: "bg-amber-100 text-amber-700 dark:bg-amber-900/50 dark:text-amber-300",
  }

  return (
    <div className="animate-in">
      <div className="mb-6">
        <h1 className="text-2xl md:text-3xl font-bold">{t("settings.title")}</h1>
        <p className="text-muted-foreground mt-1">Manage your workspace</p>
      </div>

      <div className="space-y-6 max-w-2xl">
        <Card className="border-0 shadow-md">
          <CardHeader>
            <div className="flex items-center gap-2">
              <User className="h-4 w-4 text-primary" />
              <CardTitle className="text-base">Profile</CardTitle>
            </div>
          </CardHeader>
          <CardContent>
            <div className="flex items-center gap-6">
              <div className="relative group">
                <div className="w-20 h-20 rounded-full overflow-hidden bg-gradient-primary/10 flex items-center justify-center">
                  {user?.avatar_url ? (
                    <img src={`${user.avatar_url}?t=${Date.now()}`} alt="Avatar" className="w-full h-full object-cover" />
                  ) : (
                    <User className="h-8 w-8 text-primary/60" />
                  )}
                </div>
                <button
                  onClick={() => fileInputRef.current?.click()}
                  className="absolute inset-0 flex items-center justify-center bg-black/40 rounded-full opacity-0 group-hover:opacity-100 transition-opacity"
                >
                  <Camera className="h-5 w-5 text-white" />
                </button>
                <input
                  ref={fileInputRef}
                  type="file"
                  accept="image/*"
                  className="hidden"
                  onChange={handleAvatarUpload}
                />
              </div>
              <div className="flex-1 min-w-0">
                <p className="font-medium truncate">{user?.full_name || user?.email}</p>
                <p className="text-sm text-muted-foreground">{user?.email}</p>
                <div className="flex gap-2 mt-2">
                  <Button
                    size="sm"
                    variant="outline"
                    disabled={avatarUploading}
                    onClick={() => fileInputRef.current?.click()}
                  >
                    {avatarUploading ? (
                      <span className="h-4 w-4 rounded-full border-2 border-primary/30 border-t-primary animate-spin" />
                    ) : (
                      <Camera className="h-3.5 w-3.5 mr-1.5" />
                    )}
                    Upload
                  </Button>
                  {user?.avatar_url && (
                    <Button size="sm" variant="outline" className="text-destructive hover:text-destructive" onClick={handleAvatarDelete}>
                      <Trash2 className="h-3.5 w-3.5 mr-1.5" />
                      Remove
                    </Button>
                  )}
                </div>
              </div>
            </div>
          </CardContent>
        </Card>

        <Card className="border-0 shadow-md">
          <CardHeader>
            <div className="flex items-center gap-2">
              <Settings2 className="h-4 w-4 text-primary" />
              <CardTitle className="text-base">{t("settings.workspace_details")}</CardTitle>
            </div>
          </CardHeader>
          <CardContent>
            <form onSubmit={update} className="space-y-4">
              <div className="space-y-2">
                <label className="text-sm font-medium">{t("settings.name")}</label>
                <Input value={name} onChange={(e) => setName(e.target.value)} required />
              </div>
              <div className="space-y-2">
                <label className="text-sm font-medium">{t("settings.description")}</label>
                <Input value={desc} onChange={(e) => setDesc(e.target.value)} placeholder="Optional description" />
              </div>
              <Button type="submit">{t("settings.save")}</Button>
            </form>
          </CardContent>
        </Card>

        <Card className="border-0 shadow-md">
          <CardHeader>
            <div className="flex items-center gap-2">
              <Shield className="h-4 w-4 text-primary" />
              <CardTitle className="text-base">{t("settings.plan")}</CardTitle>
            </div>
          </CardHeader>
          <CardContent>
            <div className="flex items-center gap-2 mb-4">
              <span className={`px-2.5 py-1 rounded-full text-xs font-semibold uppercase tracking-wider ${planColors[plan] || planColors.free}`}>
                {plan}
              </span>
            </div>
            {features && (
              <div className="space-y-3">
                <div className="flex items-center justify-between p-3 rounded-lg bg-secondary/50">
                  <span className="flex items-center gap-2 text-sm">
                    <Users className="h-4 w-4 text-muted-foreground" />
                    {t("settings.members")}
                  </span>
                  <span className="text-sm font-medium">{features.usage.members}/{features.limits.max_members}</span>
                </div>
                <div className="flex items-center justify-between p-3 rounded-lg bg-secondary/50">
                  <span className="flex items-center gap-2 text-sm">
                    <FolderKanban className="h-4 w-4 text-muted-foreground" />
                    {t("settings.projects")}
                  </span>
                  <span className="text-sm font-medium">{features.usage.projects}/{features.limits.max_projects}</span>
                </div>
              </div>
            )}
          </CardContent>
        </Card>
      </div>
    </div>
  )
}
