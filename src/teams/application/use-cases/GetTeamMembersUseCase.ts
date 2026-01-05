import type { ITeamRepository, ITeamMemberRepository } from '../../domain/index.ts';
import type { TeamMemberWithUser } from '../../domain/entities/Team.ts';
import { TeamNotFoundError } from '../../domain/errors/TeamErrors.ts';

export interface GetTeamMembersInput {
  teamId: string;
  activeOnly?: boolean;
}

export interface GetTeamMembersOutput {
  team: {
    id: number;
    name: string;
    tag: string;
  };
  members: TeamMemberWithUser[];
  total: number;
}

export class GetTeamMembersUseCase {
  constructor(
    private teamRepository: ITeamRepository,
    private teamMemberRepository: ITeamMemberRepository
  ) {}

  async execute(input: GetTeamMembersInput): Promise<GetTeamMembersOutput> {
    const team = await this.teamRepository.findById(input.teamId);
    
    if (!team) {
      throw new TeamNotFoundError();
    }

    const members = await this.teamMemberRepository.findByTeamId(team.id, input.activeOnly);

    return {
      team: {
        id: team.id,
        name: team.name,
        tag: team.tag
      },
      members,
      total: members.length
    };
  }
}
