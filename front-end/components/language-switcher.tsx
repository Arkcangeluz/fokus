"use client"

import { useTranslation } from "@/lib/i18n/language-provider"
import { Globe } from "lucide-react"

export function LanguageSwitcher() {
  const { language, setLanguage } = useTranslation()

  return (
    <button
      onClick={() => setLanguage(language === "es" ? "en" : "es")}
      className="flex items-center gap-1.5 text-sm text-muted-foreground hover:text-foreground transition-colors px-2 py-1 rounded-lg hover:bg-accent"
      title={language === "es" ? "Switch to English" : "Cambiar a Español"}
    >
      <Globe className="h-3.5 w-3.5" />
      <span className="uppercase font-semibold text-[11px] tracking-wider">{language === "es" ? "EN" : "ES"}</span>
    </button>
  )
}
