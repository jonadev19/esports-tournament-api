import type { Team, TeamWithOwner } from '../entities/Team.ts';

export interface CreateTeamData {
  name: string;
  tag: string;
  logoUrl?: string;
  ownerId: number;
}

export interface ITeamRepository {
  create(data: CreateTeamData): Promise<Team>;
  findById(id: string): Promise<TeamWithOwner | null>;
  findAll(activeOnly?: boolean): Promise<TeamWithOwner[]>;
  update(id: number, data: Partial<CreateTeamData>): Promise<Team | null>;
  deactivate(id: number): Promise<boolean>;
  existsByName(name: string): Promise<boolean>;
  existsByTag(tag: string): Promise<boolean>;
}
