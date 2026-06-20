"use client"

import { useState } from "react"
import { useAuth } from "@/lib/auth-context"
import { useTranslation } from "@/lib/i18n/language-provider"
import { LanguageSwitcher } from "@/components/language-switcher"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { ThemeToggle } from "@/components/ui/theme-toggle"
import Link from "next/link"

export default function RegisterPage() {
  const { t } = useTranslation()
  const [email, setEmail] = useState("")
  const [password, setPassword] = useState("")
  const [fullName, setFullName] = useState("")
  const [error, setError] = useState("")
  const [loading, setLoading] = useState(false)
  const { register } = useAuth()

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setError("")
    setLoading(true)
    try {
      await register(email, password, fullName)
    } catch (err: any) {
      setError(err.response?.data?.detail || t("register.failed"))
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="min-h-screen flex items-center justify-center relative overflow-hidden bg-gradient-to-br from-violet-50 via-white to-indigo-50 dark:from-slate-950 dark:via-slate-900 dark:to-indigo-950">
      <div className="absolute inset-0 bg-grid opacity-[0.03] dark:opacity-[0.05]" />
      <div className="absolute top-0 left-1/2 -translate-x-1/2 w-[800px] h-[600px] bg-gradient-radial from-violet-500/10 via-transparent to-transparent dark:from-violet-500/5 pointer-events-none" />

      <div className="fixed top-4 right-4 z-10 flex items-center gap-2">
        <ThemeToggle />
        <LanguageSwitcher />
      </div>

      <div className="animate-in w-full max-w-md mx-auto p-4">
        <div className="text-center mb-8">
          <div className="inline-flex items-center justify-center w-14 h-14 rounded-2xl bg-gradient-primary shadow-lg shadow-violet-500/25 mb-4">
            <span className="text-2xl font-bold text-white">TM</span>
          </div>
          <h1 className="text-3xl font-bold tracking-tight">{t("register.title")}</h1>
          <p className="text-muted-foreground mt-2">{t("register.subtitle")}</p>
        </div>

        <Card className="border-0 shadow-xl shadow-violet-500/5 dark:shadow-violet-500/10">
          <CardHeader className="text-center pb-2">
            <CardTitle className="text-xl">{t("register.get_started")}</CardTitle>
            <CardDescription>{t("register.fill_details")}</CardDescription>
          </CardHeader>
          <CardContent>
            <form onSubmit={handleSubmit} className="space-y-4">
              <div className="space-y-2">
                <label className="text-sm font-medium">{t("register.full_name")}</label>
                <Input
                  value={fullName}
                  onChange={(e) => setFullName(e.target.value)}
                  placeholder={t("register.full_name_placeholder")}
                />
              </div>
              <div className="space-y-2">
                <label className="text-sm font-medium">{t("register.email")}</label>
                <Input
                  type="email"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  required
                  placeholder={t("register.email_placeholder")}
                />
              </div>
              <div className="space-y-2">
                <label className="text-sm font-medium">{t("register.password")}</label>
                <Input
                  type="password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  required
                  placeholder={t("register.password_placeholder")}
                  minLength={6}
                />
              </div>
              {error && (
                <div className="p-3 rounded-lg bg-destructive/10 border border-destructive/20 text-sm text-destructive">
                  {error}
                </div>
              )}
              <Button type="submit" className="w-full h-11" disabled={loading}>
                {loading ? (
                  <span className="flex items-center gap-2">
                    <span className="h-4 w-4 rounded-full border-2 border-white/30 border-t-white animate-spin" />
                    {t("common.loading")}
                  </span>
                ) : (
                  t("register.create_account")
                )}
              </Button>
            </form>
            <p className="text-center text-sm text-muted-foreground mt-6">
              {t("register.has_account")}{" "}
              <Link href="/auth/login" className="text-primary font-medium hover:underline">
                {t("register.sign_in_link")}
              </Link>
            </p>
          </CardContent>
        </Card>
      </div>
    </div>
  )
}
