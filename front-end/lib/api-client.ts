import axios from "axios"

function getApiOrigin(): string {
  if (typeof window !== "undefined") {
    return window.location.origin
  }
  return process.env.NEXT_PUBLIC_API_URL || "http://localhost:8000"
}

const api = axios.create()

api.interceptors.request.use((config) => {
  if (typeof window !== "undefined") {
    const token = localStorage.getItem("access_token")
    if (token) {
      config.headers.Authorization = `Bearer ${token}`
    }
  }
  const origin = getApiOrigin()
  if (config.url && !config.url.startsWith("http")) {
    config.url = `${origin}${config.url}`
  }
  config.baseURL = undefined
  return config
})

api.interceptors.response.use(
  (response) => response,
  async (error) => {
    const originalRequest = error.config
    if (error.response?.status === 401 && !originalRequest._retry) {
      originalRequest._retry = true
      const refreshToken = typeof window !== "undefined" ? localStorage.getItem("refresh_token") : null
      if (refreshToken) {
        try {
          const res = await axios.post(`${getApiOrigin()}/api/v1/auth/refresh`, {
            refresh_token: refreshToken,
          })
          localStorage.setItem("access_token", res.data.access_token)
          localStorage.setItem("refresh_token", res.data.refresh_token)
          originalRequest.headers.Authorization = `Bearer ${res.data.access_token}`
          return api(originalRequest)
        } catch {
          localStorage.removeItem("access_token")
          localStorage.removeItem("refresh_token")
          if (typeof window !== "undefined") {
            window.location.href = "/auth/login"
          }
        }
      }
    }
    return Promise.reject(error)
  }
)

export default api
