import express from 'express';
import { teamRoutes } from './teams/index.ts';

const app = express();

// Middlewares
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Rutas
app.get('/health', (req, res) => {
  res.status(200).send('OK');
});

app.use('/api/teams', teamRoutes);

export { app }
export default app;