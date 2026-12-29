# SheD backend

## First time (Ubuntu on WSL)
    bash setup.sh you@gmail.com

## Every day
    bash start.sh
Check: http://localhost:4000/health

## Build and run production
    npm run build
    npm start

## Database
    npm run db:migrate   # after editing schema.prisma
    npm run db:studio    # browse data
