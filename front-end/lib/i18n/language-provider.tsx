"use client"

import React, { createContext, useContext, useState, useCallback, useEffect } from "react"
import es from "./es.json"
import en from "./en.json"

const translations: Record<string, Record<string, string>> = { es, en }

type Language = "es" | "en"

type LanguageContextType = {
  language: Language
  setLanguage: (lang: Language) => void
  t: (key: string, params?: Record<string, string | number>) => string
}

const LanguageContext = createContext<LanguageContextType | undefined>(undefined)

function getSavedLanguage(): Language {
  if (typeof window !== "undefined") {
    const saved = localStorage.getItem("language") as Language | null
    if (saved && (saved === "es" || saved === "en")) return saved
  }
  return "es"
}

export function LanguageProvider({ children }: { children: React.ReactNode }) {
  const [language, setLanguageState] = useState<Language>("es")

  useEffect(() => {
    setLanguageState(getSavedLanguage())
  }, [])

  const setLanguage = useCallback((lang: Language) => {
    setLanguageState(lang)
    localStorage.setItem("language", lang)
    document.documentElement.lang = lang === "es" ? "es" : "en"
  }, [])

  const t = useCallback(
    (key: string, params?: Record<string, string | number>): string => {
      const value = translations[language]?.[key]
      if (!value) return key
      if (!params) return value
      return value.replace(/\{(\w+)\}/g, (_, k) => String(params[k] ?? `{${k}}`))
    },
    [language]
  )

  return (
    <LanguageContext.Provider value={{ language, setLanguage, t }}>
      {children}
    </LanguageContext.Provider>
  )
}

export function useTranslation() {
  const context = useContext(LanguageContext)
  if (!context) throw new Error("useTranslation must be used within LanguageProvider")
  return context
}
