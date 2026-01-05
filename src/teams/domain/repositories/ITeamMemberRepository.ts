import type { TeamMember, TeamMemberWithUser, MemberRole } from '../entities/Team.ts';

export interface AddMemberData {
  teamId: number;
  userId: number;
  gamePlayerId: string;
  role: MemberRole;
}

export interface UpdateMemberData {
  gamePlayerId?: string;
  role?: MemberRole;
  isActive?: boolean;
}

export interface ITeamMemberRepository {
  add(data: AddMemberData): Promise<TeamMember>;
  findByTeamId(teamId: number, activeOnly?: boolean): Promise<TeamMemberWithUser[]>;
  findById(memberId: number): Promise<TeamMember | null>;
  findByIdAndTeam(memberId: number, teamId: string): Promise<TeamMemberWithUser | null>;
  update(memberId: number, data: UpdateMemberData): Promise<TeamMember | null>;
  remove(memberId: number): Promise<boolean>;
  isPlayerActiveInAnyTeam(userId: number, excludeMemberId?: number): Promise<{ isActive: boolean; teamName?: string; teamTag?: string }>;
}
