import type { ITeamRepository } from '../../domain/index.ts';
import type { TeamWithOwner } from '../../domain/entities/Team.ts';

export interface GetAllTeamsOutput {
  teams: TeamWithOwner[];
  total: number;
}

export class GetAllTeamsUseCase {
  constructor(private teamRepository: ITeamRepository) {}

  async execute(): Promise<GetAllTeamsOutput> {
    const teams = await this.teamRepository.findAll(true);
    return {
      teams,
      total: teams.length
    };
  }
}
