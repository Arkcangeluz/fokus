import { NextResponse } from "next/server"
import type { NextRequest } from "next/server"

export function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl
  const token = request.cookies.get("token")?.value ||
    request.headers.get("authorization")?.replace("Bearer ", "") ||
    request.cookies.get("access_token")?.value

  const authPaths = ["/auth/login", "/auth/register"]
  const protectedPaths = ["/dashboard", "/workspaces", "/habits"]
  const isAuthPage = authPaths.some((p) => pathname.startsWith(p))
  const isProtected = protectedPaths.some((p) => pathname.startsWith(p))

  if (pathname === "/login") {
    return NextResponse.redirect(new URL("/auth/login", request.url))
  }
  if (pathname === "/register") {
    return NextResponse.redirect(new URL("/auth/register", request.url))
  }

  if (pathname === "/") {
    if (token) return NextResponse.redirect(new URL("/dashboard", request.url))
    return NextResponse.redirect(new URL("/auth/login", request.url))
  }

  if (isAuthPage && token) {
    return NextResponse.redirect(new URL("/dashboard", request.url))
  }

  if (isProtected && !token) {
    const loginUrl = new URL("/auth/login", request.url)
    loginUrl.searchParams.set("redirect", pathname)
    return NextResponse.redirect(loginUrl)
  }

  return NextResponse.next()
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico|api).*)"],
}
