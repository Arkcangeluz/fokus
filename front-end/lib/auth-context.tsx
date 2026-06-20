"use client"

import React, { createContext, useContext, useState, useEffect, useCallback } from "react"
import api from "./api-client"
import { useRouter } from "next/navigation"

type User = {
  _id: string
  email: string
  full_name?: string
  mana: number
  avatar_url?: string
}

type AuthContextType = {
  user: User | null
  loading: boolean
  login: (email: string, password: string) => Promise<void>
  register: (email: string, password: string, full_name?: string) => Promise<void>
  logout: () => void
  fetchUser: () => Promise<void>
}

const AuthContext = createContext<AuthContextType | undefined>(undefined)

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<User | null>(null)
  const [loading, setLoading] = useState(true)
  const router = useRouter()

  const fetchUser = useCallback(async () => {
    const token = localStorage.getItem("access_token")
    if (!token) {
      setLoading(false)
      return
    }
    try {
      const res = await api.get("/api/v1/auth/me")
      setUser(res.data)
    } catch {
      localStorage.removeItem("access_token")
      localStorage.removeItem("refresh_token")
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    fetchUser()
  }, [fetchUser])

  const setCookie = (name: string, value: string, days: number) => {
    const expires = new Date(Date.now() + days * 864e5).toUTCString()
    document.cookie = `${name}=${encodeURIComponent(value)}; expires=${expires}; path=/`
  }

  const removeCookie = (name: string) => {
    document.cookie = `${name}=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/`
  }

  const login = async (email: string, password: string) => {
    const res = await api.post("/api/v1/auth/login", { email, password })
    localStorage.setItem("access_token", res.data.access_token)
    localStorage.setItem("refresh_token", res.data.refresh_token)
    setCookie("access_token", res.data.access_token, 7)
    setCookie("refresh_token", res.data.refresh_token, 7)
    await fetchUser()
    router.push("/dashboard")
  }

  const register = async (email: string, password: string, full_name?: string) => {
    await api.post("/api/v1/auth/register", {
      email,
      password,
      full_name: full_name || email.split("@")[0],
    })
    await login(email, password)
  }

  const logout = () => {
    localStorage.removeItem("access_token")
    localStorage.removeItem("refresh_token")
    removeCookie("access_token")
    removeCookie("refresh_token")
    setUser(null)
    router.push("/login")
  }

  return (
      <AuthContext.Provider value={{ user, loading, login, register, logout, fetchUser }}>
      {children}
    </AuthContext.Provider>
  )
}

export function useAuth() {
  const context = useContext(AuthContext)
  if (!context) throw new Error("useAuth must be used within AuthProvider")
  return context
}
