import type { ITeamRepository, ITeamMemberRepository } from '../../domain/index.ts';
import type { TeamWithOwner, TeamMemberWithUser } from '../../domain/entities/Team.ts';
import { TeamNotFoundError } from '../../domain/errors/TeamErrors.ts';

export interface GetTeamByIdInput {
  id: string;
}

export interface GetTeamByIdOutput {
  team: TeamWithOwner;
  members: TeamMemberWithUser[];
}

export class GetTeamByIdUseCase {
  constructor(
    private teamRepository: ITeamRepository,
    private teamMemberRepository: ITeamMemberRepository
  ) {}

  async execute(input: GetTeamByIdInput): Promise<GetTeamByIdOutput> {
    const team = await this.teamRepository.findById(input.id);
    
    if (!team) {
      throw new TeamNotFoundError();
    }

    const members = await this.teamMemberRepository.findByTeamId(team.id);

    return { team, members };
  }
}
