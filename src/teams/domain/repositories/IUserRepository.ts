export interface User {
  id: number;
  publicId: string;
  username: string;
  email: string;
}

export interface IUserRepository {
  findById(id: number): Promise<User | null>;
  exists(id: number): Promise<boolean>;
}
