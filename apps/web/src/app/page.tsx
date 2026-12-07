"use client";

import { useStudioStore } from "@/store/useStudioStore";
import { Dashboard } from "@/components/dashboard/Dashboard";
import { StudioWorkspace } from "@/components/studio/StudioWorkspace";

export default function HomePage() {
  const activeSessionId = useStudioStore((s) => s.activeSessionId);

  return activeSessionId ? <StudioWorkspace /> : <Dashboard />;
}
