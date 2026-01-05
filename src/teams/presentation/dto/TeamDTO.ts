import { z } from 'zod';

export const CreateTeamSchema = z.object({
  name: z.string().min(1, 'El nombre es requerido').max(100),
  tag: z.string().min(1, 'El tag es requerido').max(10),
  logo_url: z.string().url().optional(),
  owner_id: z.number().int().positive('El owner_id debe ser un número positivo')
});

export const AddTeamMemberSchema = z.object({
  user_id: z.number().int().positive('El user_id debe ser un número positivo'),
  game_player_id: z.string().min(1, 'El game_player_id es requerido').max(100),
  role: z.enum(['captain', 'player', 'substitute', 'coach']).optional().default('player')
});

export const UpdateTeamMemberSchema = z.object({
  game_player_id: z.string().min(1).max(100).optional(),
  role: z.enum(['captain', 'player', 'substitute', 'coach']).optional(),
  is_active: z.boolean().optional()
}).refine(data => Object.keys(data).length > 0, {
  message: 'Debe proporcionar al menos un campo para actualizar'
});

export type CreateTeamDTO = z.infer<typeof CreateTeamSchema>;
export type AddTeamMemberDTO = z.infer<typeof AddTeamMemberSchema>;
export type UpdateTeamMemberDTO = z.infer<typeof UpdateTeamMemberSchema>;
