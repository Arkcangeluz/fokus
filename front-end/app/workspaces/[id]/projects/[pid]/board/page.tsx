"use client"

import { useParams } from "next/navigation"
import BoardContent from "@/components/board/board-content"

export default function ProjectBoardPage() {
  const { id, pid } = useParams()
  return <BoardContent workspaceId={id as string} projectId={pid as string} />
}
