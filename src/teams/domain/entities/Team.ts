export type MemberRole = 'captain' | 'player' | 'substitute' | 'coach';

export interface Team {
  id: number;
  publicId: string;
  name: string;
  tag: string;
  logoUrl?: string;
  ownerId: number;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

export interface TeamMember {
  id: number;
  teamId: number;
  userId: number;
  gamePlayerId: string;
  role: MemberRole;
  isActive: boolean;
  joinedAt: Date;
  leftAt?: Date;
}

export interface TeamWithMembers extends Team {
  members: TeamMember[];
}

export interface TeamWithOwner extends Team {
  ownerUsername?: string;
  ownerEmail?: string;
}

export interface TeamMemberWithUser extends TeamMember {
  username?: string;
  email?: string;
  userPublicId?: string;
}
