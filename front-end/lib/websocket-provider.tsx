"use client"

import React, { createContext, useContext, useEffect, useRef, useState, useCallback } from "react"

type WSEvent = {
  type: string
  event: string
  project_id?: string
  task_id?: string
  column_id?: string
  data?: any
}

type WSContextType = {
  lastEvent: WSEvent | null
  connected: boolean
}

const WSContext = createContext<WSContextType>({ lastEvent: null, connected: false })

export function WebSocketProvider({ workspaceId, children }: { workspaceId: string; children: React.ReactNode }) {
  const [lastEvent, setLastEvent] = useState<WSEvent | null>(null)
  const [connected, setConnected] = useState(false)
  const wsRef = useRef<WebSocket | null>(null)
  const reconnectTimeoutRef = useRef<ReturnType<typeof setTimeout>>()

  const connect = useCallback(() => {
    const token = localStorage.getItem("access_token")
    if (!token) return

    let apiUrl = process.env.NEXT_PUBLIC_API_URL || "http://localhost:8000"
    apiUrl = apiUrl.replace(/\/$/, "")
    const parsed = new URL(apiUrl)
    const hostname = parsed.hostname === "localhost" ? window.location.hostname : parsed.hostname
    const port = parsed.port ? `:${parsed.port}` : ""
    const wsBase = `${parsed.protocol === "https:" ? "wss:" : "ws:"}//${hostname}${port}`
    const url = `${wsBase}/api/v1/ws/${workspaceId}?token=${encodeURIComponent(token)}`
    console.debug("[WS] connecting to", url)

    const ws = new WebSocket(url)
    wsRef.current = ws

    ws.onopen = () => {
      console.debug("[WS] connected")
      setConnected(true)
    }

    ws.onmessage = (event) => {
      try {
        const data = JSON.parse(event.data) as WSEvent
        setLastEvent(data)
      } catch { /* ignore parse errors */ }
    }

    ws.onclose = (e) => {
      console.debug("[WS] disconnected", e.code, e.reason)
      setConnected(false)
      reconnectTimeoutRef.current = setTimeout(connect, 3000)
    }

    ws.onerror = (e) => {
      console.debug("[WS] error")
    }
  }, [workspaceId])

  useEffect(() => {
    connect()
    return () => {
      clearTimeout(reconnectTimeoutRef.current)
      wsRef.current?.close()
    }
  }, [connect])

  return (
    <WSContext.Provider value={{ lastEvent, connected }}>
      {children}
    </WSContext.Provider>
  )
}

export function useWebSocket() {
  return useContext(WSContext)
}
