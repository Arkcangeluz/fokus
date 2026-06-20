"use client"

import { useEffect, useState } from "react"
import { useTranslation } from "@/lib/i18n/language-provider"
import { LanguageSwitcher } from "@/components/language-switcher"
import { ThemeToggle } from "@/components/ui/theme-toggle"
import api from "@/lib/api-client"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Trash2, Plus, Sparkles, CheckCircle2, ArrowLeft, Flame, Target } from "lucide-react"
import Link from "next/link"

type Habit = {
  _id: string
  name: string
  description?: string
  frequency: string
  streak: number
  mana_reward: number
  last_completed: string | null
}

export default function HabitsPage() {
  const { t } = useTranslation()
  const [habits, setHabits] = useState<Habit[]>([])
  const [showCreate, setShowCreate] = useState(false)
  const [name, setName] = useState("")
  const [frequency, setFrequency] = useState("daily")

  const load = () => api.get("/api/v1/habits").then((res) => setHabits(res.data)).catch(() => {})
  useEffect(() => { load() }, [])

  const create = async (e: React.FormEvent) => {
    e.preventDefault()
    try {
      await api.post("/api/v1/habits", { name, frequency })
      setName("")
      setShowCreate(false)
      load()
    } catch {}
  }

  const complete = async (hid: string) => {
    try {
      await api.put(`/api/v1/habits/${hid}/complete`)
      load()
    } catch {}
  }

  const del = async (hid: string) => {
    try {
      await api.delete(`/api/v1/habits/${hid}`)
      load()
    } catch {}
  }

  const frequencyColors: Record<string, string> = {
    daily: "bg-blue-500/10 text-blue-600 dark:text-blue-400",
    weekly: "bg-violet-500/10 text-violet-600 dark:text-violet-400",
    monthly: "bg-amber-500/10 text-amber-600 dark:text-amber-400",
  }

  return (
    <div className="min-h-screen bg-gradient-to-br from-violet-50 via-white to-indigo-50 dark:from-slate-950 dark:via-slate-900 dark:to-indigo-950">
      <div className="absolute inset-0 bg-grid opacity-[0.02] dark:opacity-[0.03] pointer-events-none" />
      <div className="absolute top-0 left-1/2 -translate-x-1/2 w-[800px] h-[500px] bg-gradient-radial from-violet-500/8 via-transparent to-transparent dark:from-violet-500/5 pointer-events-none" />

      <header className="relative border-b bg-white/70 dark:bg-slate-950/70 backdrop-blur-xl">
        <div className="max-w-4xl mx-auto px-4 md:px-6 h-14 md:h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <Link href="/dashboard" className="flex items-center justify-center w-8 h-8 rounded-lg bg-gradient-primary shadow-sm">
              <span className="text-xs font-bold text-white">TM</span>
            </Link>
            <h1 className="text-lg md:text-xl font-bold">{t("habits.title")}</h1>
          </div>
          <div className="flex items-center gap-2">
            <ThemeToggle />
            <LanguageSwitcher />
          </div>
        </div>
      </header>

      <main className="relative max-w-4xl mx-auto px-4 md:px-6 py-6 md:py-8 animate-in">
        <Link href="/dashboard" className="inline-flex items-center gap-1.5 text-sm text-muted-foreground hover:text-foreground transition-colors mb-6">
          <ArrowLeft className="h-4 w-4" />
          Dashboard
        </Link>

        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-6">
          <div>
            <h2 className="text-2xl md:text-3xl font-bold tracking-tight">{t("habits.title")}</h2>
            <p className="text-sm md:text-base text-muted-foreground mt-1">{t("habits.subtitle")}</p>
          </div>
          <Button onClick={() => setShowCreate(true)} className="w-full sm:w-auto shadow-lg shadow-primary/20">
            <Plus className="h-4 w-4 mr-2" /> {t("habits.new_habit")}
          </Button>
        </div>

        {showCreate && (
          <Card className="mb-6 border-0 shadow-xl shadow-violet-500/5 animate-slide-up">
            <CardHeader>
              <CardTitle className="text-lg">{t("habits.new_habit_title")}</CardTitle>
            </CardHeader>
            <CardContent>
              <form onSubmit={create} className="space-y-4">
                <Input value={name} onChange={(e) => setName(e.target.value)} placeholder={t("habits.habit_name")} required />
                <select
                  value={frequency}
                  onChange={(e) => setFrequency(e.target.value)}
                  className="flex h-10 w-full rounded-xl border-2 border-input bg-background/50 px-3 text-sm focus:outline-none focus:ring-2 focus:ring-ring/20 focus:border-primary transition-all"
                >
                  <option value="daily">{t("habits.daily")}</option>
                  <option value="weekly">{t("habits.weekly")}</option>
                  <option value="monthly">{t("habits.monthly")}</option>
                </select>
                <div className="flex flex-col sm:flex-row gap-2">
                  <Button type="submit">{t("habits.create")}</Button>
                  <Button type="button" variant="outline" onClick={() => setShowCreate(false)}>{t("habits.cancel")}</Button>
                </div>
              </form>
            </CardContent>
          </Card>
        )}

        {habits.length === 0 ? (
          <Card className="text-center py-12 md:py-16 border-0 shadow-md">
            <CardContent>
              <div className="inline-flex items-center justify-center w-16 h-16 rounded-2xl bg-primary/10 mb-4">
                <Target className="h-8 w-8 text-primary" />
              </div>
              <h3 className="text-lg font-semibold mb-2">{t("habits.title")}</h3>
              <p className="text-muted-foreground mb-6">{t("habits.empty")}</p>
              <Button onClick={() => setShowCreate(true)} className="shadow-lg shadow-primary/20">
                <Plus className="h-4 w-4 mr-2" /> {t("habits.new_habit")}
              </Button>
            </CardContent>
          </Card>
        ) : (
          <div className="space-y-3">
            {habits.map((h, i) => (
              <Card key={h._id} className="border-0 shadow-sm hover:shadow-md transition-all duration-200 hover:-translate-y-0.5" style={{ animationDelay: `${i * 60}ms` }}>
                <div className="flex items-center gap-4 p-5">
                  <button
                    onClick={() => complete(h._id)}
                    className="flex items-center justify-center w-10 h-10 rounded-xl border-2 border-primary/20 hover:border-primary hover:bg-primary/10 transition-all duration-200 flex-shrink-0 group"
                  >
                    <CheckCircle2 className="h-5 w-5 text-primary/40 group-hover:text-primary transition-colors" />
                  </button>

                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2 mb-0.5">
                      <h3 className="font-semibold truncate">{h.name}</h3>
                      <span className={`px-2 py-0.5 rounded-full text-[10px] font-medium ${frequencyColors[h.frequency] || frequencyColors.daily}`}>
                        {t(`habits.${h.frequency}`)}
                      </span>
                    </div>
                    {h.description && (
                      <p className="text-sm text-muted-foreground truncate">{h.description}</p>
                    )}
                  </div>

                  <div className="flex items-center gap-4 flex-shrink-0">
                    {h.streak > 0 && (
                      <div className="flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-orange-500/10 text-orange-600 dark:text-orange-400">
                        <Flame className="h-3.5 w-3.5" />
                        <span className="text-sm font-bold">{h.streak}</span>
                        <span className="text-xs">{t("habits.day_streak")}</span>
                      </div>
                    )}
                    <div className="flex items-center gap-1 text-xs text-muted-foreground">
                      <Sparkles className="h-3 w-3 text-yellow-500" />
                      <span>+{h.mana_reward}</span>
                    </div>
                    <Button variant="ghost" size="icon" className="h-8 w-8 text-muted-foreground hover:text-destructive" onClick={() => del(h._id)}>
                      <Trash2 className="h-4 w-4" />
                    </Button>
                  </div>
                </div>
              </Card>
            ))}
          </div>
        )}
      </main>
    </div>
  )
}
